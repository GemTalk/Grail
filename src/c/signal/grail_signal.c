/* grail_signal.c -- how a signal sent to ./grail reaches the Python program.
 *
 * WHY C AT ALL.  The handler sigaction(2) takes is a C function, and GemStone
 * can make one from Smalltalk (CCallin) only with native code, which Darwin
 * arm64 does not have.
 *
 * WHAT THE HANDLER DOES.  What CPython's does (trip_signal in
 * Modules/signalmodule.c): it notes the number and has the interpreter asked to
 * look.  CPython's interpreter looks between two bytecodes.  The VM's way to
 * be asked is a soft break, GciSoftBreak(), and a thread of this library's
 * calls it, which can choose when (until_it_stays).  The VM then signals a
 * Break between two bytecodes, and Break >> _signal (src/Grail-Kernel) has
 * Python's handler run there.
 *
 * A break that arrives while C runs is dropped, one that arrives on a Python
 * thread other than the main one is not for it, and one that arrives in the
 * kernel's scheduler cannot be served there.  So the number stays noted until
 * PyProcessSignals takes it, and the thread asks again until then.  The main
 * thread also looks by itself while it waits.
 *
 * WHICH THREAD.  The VM blocks these signals in every thread and lets one of
 * its own take them.  A signal the program wants is unblocked in the thread
 * that runs Smalltalk, which is the one that calls these functions.
 */
#include <dlfcn.h>
#include <fcntl.h>
#include <pthread.h>
#include <semaphore.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#ifdef __linux__
#include <link.h>
#endif

#define NUMBERS 65

/* flags[n]: signal n has arrived and has not been taken.  flags[0]: one has.
 * flags[SERVED]: Smalltalk sets it when a break gets through to it, to TOO_EARLY
 * when that came where no handler may raise.  flags[TICKS]: it counts there when
 * it changes processes.  flags[WAITING]: the main thread waits, and looks for a
 * signal itself every 20 ms.  Smalltalk reads and writes them where they are
 * (grail_signal_flags). */
#define SERVED NUMBERS
#define TOO_EARLY 2
#define TICKS (NUMBERS + 1)
#define WAITING (NUMBERS + 2)
static volatile unsigned char flags[NUMBERS + 3];

static void (*soft_break)(void);

/* What the VM had for a signal before the first change to it. */
static struct sigaction gems_action[NUMBERS];
static unsigned char gems_blocked[NUMBERS];
static unsigned char changed[NUMBERS];

/* Signals that end the program: see grail_signal_catch. */
static volatile unsigned char fatal[NUMBERS];
static volatile time_t since[NUMBERS];

/* The program has ended, or is ending by this signal: the VM is not asked any
 * more, and what arrives is only noted. */
static volatile int finished;
static int ends_with;

/* Posted by the handler, for remind(). */
static sem_t *reminder;

static long microseconds(void)
{
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    return now.tv_sec * 1000000 + now.tv_nsec / 1000;
}

/* Wait until the session has stayed in one process for 2 ms, or for two of the
 * main thread's waits, when it is in one; or for a second, whatever happens.
 *
 * The VM can lose a break that is asked for just as it goes from one process to
 * another, in native code, and then it serves no later one either.  Measured
 * with a loop over a generator, which does little else: one request in 1,100
 * to 4,600, and none in four million elsewhere.  A program is not asked there:
 * a generator that is resumed, and the main thread between two waits, look by
 * themselves (PyProcessSignals ___switches___ and ___slices___:do:). */
static void until_it_stays(long *since, unsigned char *ticks)
{
    struct timespec pause = { 0, 500 * 1000 };
    long start = microseconds();
    while (flags[0] && !finished) {
        long now = microseconds();
        if (!*since || flags[TICKS] != *ticks) {
            *ticks = flags[TICKS];
            *since = now;
        }
        if (now - *since >= (flags[WAITING] ? 40000 : 2000) || now - start > 1000000) return;
        nanosleep(&pause, 0);
    }
}

/* Ask at once, and then every 20 ms.  A program that calls one C function after
 * another is out of C for a few microseconds at a time, which that misses for
 * seconds.  So when five in a row did not get through, ask every 20 microseconds
 * until one does, for 5 ms of every 25.  Never otherwise: a break is served in
 * longer than that, and they would pile up.
 *
 * After a break that came too early ask again in 0.1 ms, 20 times in a row, and
 * then in 2 ms.  Such a program is seen where C returns, which may be just the
 * place where no handler may raise, and is in C again before long. */
static void *remind(void *unused)
{
    (void)unused;
    for (;;) {
        struct timespec pause = { 0, 2 * 1000 * 1000 }, shortly = { 0, 100 * 1000 };
        int asked = 0, early = 0, first = 1;
        unsigned char ticks = 0;
        long since = 0;
        if (sem_wait(reminder)) continue;
        while (flags[0] && !finished) {
            long start, last;
            int waited = 0;
            if (first) first = 0;
            else if (flags[SERVED] == TOO_EARLY && ++early < 20) nanosleep(&shortly, 0);
            else do nanosleep(&pause, 0);
            while (++waited < 10 && flags[0] && !finished && flags[SERVED] != TOO_EARLY);
            until_it_stays(&since, &ticks);
            if (!flags[0] || finished) break;
            if (flags[SERVED]) asked = 0;
            flags[SERVED] = 0;
            soft_break();
            if (++asked < 5) continue;
            start = last = microseconds();
            while (!flags[SERVED] && !finished && flags[TICKS] == ticks && last - start < 5000) {
                long now = microseconds();
                if (now - last < 20) continue;
                last = now;
                soft_break();
            }
        }
    }
    return 0;
}

/* Start remind(), which takes no signal itself, but for those of a fault: where
 * they are blocked one ends the process without the VM's report.  0 when it
 * runs. */
static int start_reminding(void)
{
    pthread_t thread;
    sigset_t all, mask;
    int failed;
    /* By name, for Darwin has no other; the name goes at once. */
    char name[32];
    snprintf(name, sizeof name, "/grail-%ld", (long)getpid());
    reminder = sem_open(name, O_CREAT | O_EXCL, 0600, 0);
    if (reminder == SEM_FAILED) {
        reminder = 0;
        return -1;
    }
    sem_unlink(name);
    sigfillset(&all);
    sigdelset(&all, SIGSEGV);
    sigdelset(&all, SIGBUS);
    sigdelset(&all, SIGILL);
    sigdelset(&all, SIGFPE);
    sigdelset(&all, SIGABRT);
    pthread_sigmask(SIG_SETMASK, &all, &mask);
    failed = pthread_create(&thread, 0, remind, 0);
    pthread_sigmask(SIG_SETMASK, &mask, 0);
    if (failed) return -1;
    pthread_detach(thread);
    return 0;
}

/* The handler runs on a stack of its own.  Native code runs on the stack of the
 * GsProcess, whose size is the VM's business. */
static void have_a_stack(void)
{
    stack_t stack;
    if (sigaltstack(0, &stack) || !(stack.ss_flags & SS_DISABLE)) return;
    memset(&stack, 0, sizeof stack);
    stack.ss_size = 256 * 1024;
    stack.ss_sp = malloc(stack.ss_size);
    if (stack.ss_sp && sigaltstack(&stack, 0)) free(stack.ss_sp);
}

#ifdef __linux__
static int find_gcilnk(struct dl_phdr_info *info, size_t size, void *answer)
{
    (void)size;
    if (info->dlpi_name && strstr(info->dlpi_name, "libgcilnk")) {
        *(void **)answer = dlopen(info->dlpi_name, RTLD_LAZY | RTLD_NOLOAD);
        return 1;
    }
    return 0;
}
#endif

/* Look for GciSoftBreak in the process.  1, or 0 when there is none: the
 * session is not linked into this process. */
int grail_signal_start(void)
{
    void *found = dlsym(RTLD_DEFAULT, "GciSoftBreak");
#ifdef __linux__
    /* topaz loads libgcilnk itself, which need not make its names global. */
    if (!found) {
        void *library = 0;
        dl_iterate_phdr(find_gcilnk, &library);
        if (library) found = dlsym(library, "GciSoftBreak");
    }
#endif
    if (!found) return 0;
    memcpy(&soft_break, &found, sizeof found);
    /* Without it the handler asks, once: a signal may have to wait for the next. */
    if (!reminder) start_reminding();
    have_a_stack();
    return 1;
}

static void unblock(int number, int how)
{
    sigset_t one;
    sigemptyset(&one);
    sigaddset(&one, number);
    pthread_sigmask(how, &one, 0);
}

/* The program is to end by this signal, as its default action has it. */
static void end_by(int number)
{
    struct sigaction action;
    memset(&action, 0, sizeof action);
    action.sa_handler = SIG_DFL;
    sigemptyset(&action.sa_mask);
    sigaction(number, &action, 0);
    unblock(number, SIG_UNBLOCK);
    pthread_kill(pthread_self(), number);
}

static void arrived(int number)
{
    if (fatal[number]) {
        /* The session ends in good order, unless it does not come to it: C it
         * called has not returned.  The same signal a second later ends the
         * process then. */
        struct timespec now;
        clock_gettime(CLOCK_MONOTONIC, &now);
        if (!flags[number]) since[number] = now.tv_sec;
        else if (now.tv_sec - since[number] > 1) end_by(number);
    }
    flags[number] = 1;
    flags[0] = 1;
    if (finished && !fatal[number]) return;
    if (finished || !reminder) soft_break();
    if (reminder) sem_post(reminder);
}

static int install(int number, void (*handler)(int))
{
    struct sigaction action, old;
    sigset_t one, mask;
    if (number < 1 || number >= NUMBERS) return -1;
    if (sigaction(number, 0, &old)) return -1;
    sigemptyset(&one);
    sigaddset(&one, number);
    pthread_sigmask(SIG_BLOCK, 0, &mask);
    /* One that the VM handles in any thread is how it learns of a fault in
     * itself (SIGSEGV, ...), or how its threads interrupt each other (SIGUSR2
     * on Darwin: with that taken, a wait does not end).  SIGINT's is topaz's,
     * for its own prompt at a terminal. */
    if (number != SIGINT && !changed[number] && old.sa_handler != SIG_DFL
            && old.sa_handler != SIG_IGN && sigismember(&mask, number) != 1)
        return -1;
    memset(&action, 0, sizeof action);
    action.sa_handler = handler;
    /* The VM's own reads are restarted, not failed.  But topaz ends the read of
     * a line at a terminal when its handler of SIGINT says so. */
    action.sa_flags = SA_RESTART;
    if (number == SIGINT && old.sa_handler != SIG_DFL && old.sa_handler != SIG_IGN)
        action.sa_flags = old.sa_flags & SA_RESTART;
    action.sa_flags |= SA_ONSTACK;
    sigemptyset(&action.sa_mask);
    if (sigaction(number, &action, 0)) return -1;
    pthread_sigmask(SIG_UNBLOCK, &one, 0);
    if (!changed[number]) {
        gems_action[number] = old;
        gems_blocked[number] = (unsigned char)(sigismember(&mask, number) == 1);
        changed[number] = 1;
    }
    return 0;
}

/* Have the signal noted.  ends: nobody handles it, and it is to end the
 * program.  0, or -1 where sigaction(2) refuses it or the VM needs it. */
int grail_signal_catch(int number, int ends)
{
    if (number < 1 || number >= NUMBERS) return -1;
    fatal[number] = (unsigned char)(ends != 0);
    return install(number, arrived);
}

/* SIG_IGN, really, so that a child inherits it. */
int grail_signal_ignore(int number)
{
    if (install(number, SIG_IGN)) return -1;
    flags[number] = 0;
    return 0;
}

/* As system(3) does: while a child of os.system() runs, the interrupt and quit
 * keys of the terminal are the child's.  Sent after the child has started, which
 * would inherit SIG_IGN.  Several threads may be in one at once. */
int grail_signal_leave_to_child(int on)
{
    static const int keys[2] = { SIGINT, SIGQUIT };
    static struct sigaction was[2];
    static int depth;
    int i;
    if (on ? depth++ : --depth) return 0;
    for (i = 0; i < 2; i++) {
        struct sigaction action;
        memset(&action, 0, sizeof action);
        action.sa_handler = SIG_IGN;
        sigemptyset(&action.sa_mask);
        if (on) sigaction(keys[i], &action, &was[i]);
        else sigaction(keys[i], &was[i], 0);
    }
    return 0;
}

/* The signal is the VM's again. */
int grail_signal_restore(int number)
{
    if (number < 1 || number >= NUMBERS) return -1;
    if (!changed[number]) return 0;
    if (gems_blocked[number]) unblock(number, SIG_BLOCK);
    changed[number] = 0;
    flags[number] = 0;
    return sigaction(number, &gems_action[number], 0);
}

/* The lowest number that has arrived, which is then no longer noted; or 0. */
int grail_signal_take(void)
{
    int number;
    flags[0] = 0;
    for (number = 1; number < NUMBERS; number++)
        if (flags[number]) {
            int more;
            flags[number] = 0;
            for (more = number + 1; more < NUMBERS; more++)
                if (flags[more]) flags[0] = 1;
            return number;
        }
    return 0;
}

/* Have the VM asked as if a signal had arrived: what the handler of one raised
 * is to go up again. */
int grail_signal_again(void)
{
    flags[0] = 1;
    if (reminder) sem_post(reminder);
    return 0;
}

volatile unsigned char *grail_signal_flags(void)
{
    return flags;
}

/* The program has ended: no handler runs any more. */
int grail_signal_finish(void)
{
    finished = 1;
    return 0;
}

static void at_exit(void)
{
    end_by(ends_with);
}

/* When the process exits, have it end by this signal instead, as CPython does
 * after an uncaught KeyboardInterrupt: the caller's wait() then says so, and a
 * shell stops the script or the loop the program is in. */
int grail_signal_end_by(int number)
{
    if (number < 1 || number >= NUMBERS) return -1;
    if (!ends_with && atexit(at_exit)) return -1;
    ends_with = number;
    finished = 1;
    return 0;
}
