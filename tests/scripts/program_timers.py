"""The timers of signal, pause(), and the calls that block signals and wait for
them, in a program that has the process to itself.  Run by
test_grail_launcher.sh, and the same under python3 3.14:

    ./grail tests/scripts/program_timers.py
    python3 tests/scripts/program_timers.py

It signals itself, and the children it starts through their Popen.
"""
import os
import signal
import subprocess
import sys
import threading
import time

checks = failed = 0


def check(name, got, wanted):
    global checks, failed
    checks += 1
    if got != wanted:
        failed += 1
        print('FAIL %s: got %r, want %r' % (name, got, wanted))


def raises(call, *args):
    try:
        return 'no error: %r' % (call(*args),)
    except Exception as e:
        return type(e).__name__, str(e)


def child(program, *, number=None):
    """What a program writes, and how it ends."""
    with subprocess.Popen([sys.executable, '-c', 'import os, signal, time\n' + program],
                          stdout=subprocess.PIPE, text=True) as process:
        if number is not None:
            process.stdout.readline()
            process.send_signal(number)
        return process.communicate(timeout=60)[0], process.returncode


class Raised(Exception):
    pass


def handler(number, frame):
    seen.append(number)


def raising(number, frame):
    raise Raised(number)


seen = []
ALRM, USR1 = signal.SIGALRM, signal.SIGUSR1
me = os.getpid()

# --- alarm
signal.signal(ALRM, handler)
check('no alarm is set', signal.alarm(0), 0)
check('the first alarm', signal.alarm(100), 0)
check('the seconds left', signal.alarm(1) in (99, 100), True)
start = time.monotonic()
time.sleep(1.5)
check('an alarm during a sleep', seen, [ALRM])
check('which goes on', time.monotonic() - start >= 1.49, True)
check('an alarm too far off', raises(signal.alarm, 2 ** 31)[0], 'OverflowError')
check('an alarm that is no integer', raises(signal.alarm, 1.5)[0], 'TypeError')

# --- setitimer and getitimer
seen.clear()
check('a timer that is off', signal.getitimer(signal.ITIMER_REAL), (0.0, 0.0))
check('a timer', signal.setitimer(signal.ITIMER_REAL, 0.1, 0.1), (0.0, 0.0))
while len(seen) < 3:
    pass
left, interval = signal.setitimer(signal.ITIMER_REAL, 0)
check('that repeats', (seen[:3], 0 <= left <= 0.1, interval), ([ALRM] * 3, True, 0.1))
seen.clear()
signal.setitimer(signal.ITIMER_REAL, 1e-9)
time.sleep(0.5)
check('the shortest timer', seen, [ALRM])
for which, number in (signal.ITIMER_VIRTUAL, signal.SIGVTALRM), (signal.ITIMER_PROF, signal.SIGPROF):
    seen.clear()
    signal.signal(number, handler)
    signal.setitimer(which, 0.05)
    end = time.monotonic() + 30
    while not seen and time.monotonic() < end:
        pass
    check('a timer of the processor time used', seen, [number])
check('ItimerError', (signal.ItimerError.__mro__[1], signal.ItimerError.__module__,
                      signal.ItimerError.__name__), (OSError, 'signal', 'ItimerError'))
for name, args in [('no such timer', (-1, 0)), ('a negative time', (0, -1)),
                   ('nor of a getitimer', (77,))]:
    call = signal.setitimer if len(args) > 1 else signal.getitimer
    try:
        call(*args)
        check(name, 'no error', 'ItimerError')
    except signal.ItimerError as e:
        check(name, e.errno, 22)
check('not a number', raises(signal.setitimer, 0, float('nan')),
      ('ValueError', 'Invalid value NaN (not a number)'))

# --- what a handler raises
signal.signal(ALRM, raising)
signal.setitimer(signal.ITIMER_REAL, 0.1)
try:
    while True:
        pass
except Raised as e:
    check('a timer whose handler raises', e.args, (ALRM,))
r, w = os.pipe()
signal.setitimer(signal.ITIMER_REAL, 0.1)
try:
    os.read(r, 1)
except Raised as e:
    check('in a read that waits', e.args, (ALRM,))
check('siginterrupt', signal.siginterrupt(ALRM, False), None)
check('siginterrupt of none', raises(signal.siginterrupt, 0, False),
      ('ValueError', 'signal number out of range'))

# --- pause
signal.signal(ALRM, handler)
seen.clear()
signal.setitimer(signal.ITIMER_REAL, 0.2)
check('pause', (signal.pause(), seen), (None, [ALRM]))
signal.signal(ALRM, raising)
signal.setitimer(signal.ITIMER_REAL, 0.2)
check('pause, and a handler that raises', raises(signal.pause)[0], 'Raised')

# --- the mask
signal.signal(USR1, handler)
seen.clear()
check('nothing is blocked', signal.pthread_sigmask(signal.SIG_BLOCK, []), set())
check('block one', signal.pthread_sigmask(signal.SIG_BLOCK, [USR1]), set())
check('nothing is pending', signal.sigpending(), set())
os.kill(me, USR1)
signal.raise_signal(USR1)
time.sleep(0.1)
check('a blocked signal', (seen, signal.sigpending()), ([], {USR1}))
old = signal.pthread_sigmask(signal.SIG_UNBLOCK, [USR1])
check('runs its handler once, before this returns', (seen, old), ([USR1], {USR1}))
check('the types', {type(each).__name__ for each in old}, {'Signals'})
check('SIG_SETMASK', (signal.pthread_sigmask(signal.SIG_SETMASK, {USR1, ALRM}),
                      signal.pthread_sigmask(signal.SIG_SETMASK, ())), (set(), {USR1, ALRM}))
signal.signal(USR1, raising)
signal.pthread_sigmask(signal.SIG_BLOCK, [USR1])
os.kill(me, USR1)
check('a handler that raises', raises(signal.pthread_sigmask, signal.SIG_UNBLOCK, [USR1])[0], 'Raised')
check('has the signal unblocked', signal.pthread_sigmask(signal.SIG_BLOCK, ()), set())
signal.pthread_sigmask(signal.SIG_BLOCK, [signal.SIGKILL, signal.SIGSTOP])
check('two cannot be blocked', signal.pthread_sigmask(signal.SIG_BLOCK, ()), set())
check('no such way', raises(signal.pthread_sigmask, 1700, [])[0], 'OSError')
check('no such signal', raises(signal.pthread_sigmask, signal.SIG_BLOCK, [0]),
      ('ValueError', 'signal number 0 out of range [1; %d]' % (signal.NSIG - 1)))

# --- sigwait
signal.signal(USR1, handler)
seen.clear()
signal.pthread_sigmask(signal.SIG_BLOCK, [USR1, ALRM])
os.kill(me, USR1)
check('sigwait, of one that has arrived', signal.sigwait([USR1, ALRM]), USR1)
signal.setitimer(signal.ITIMER_REAL, 0.2)
check('sigwait, of one that comes', signal.sigwait([USR1, ALRM]), ALRM)
check('no handler runs for them', (seen, signal.sigpending()), ([], set()))
got = []
waiter = threading.Thread(target=lambda: got.append(signal.sigwait([USR1])))
waiter.start()
time.sleep(0.2)
os.kill(me, USR1)
waiter.join(20)
check('sigwait in another thread', got, [USR1])
if hasattr(signal, 'sigwaitinfo'):
    os.kill(me, USR1)
    info = signal.sigwaitinfo([USR1])
    check('sigwaitinfo', (type(info).__name__, info.si_signo, info.si_pid, info.si_uid, len(info)),
          ('struct_siginfo', USR1, me, os.getuid(), 7))
    check('sigtimedwait, in vain', signal.sigtimedwait([USR1], 0.1), None)
    os.kill(me, USR1)
    check('sigtimedwait', signal.sigtimedwait([USR1], 0).si_signo, USR1)
    check('a negative timeout', raises(signal.sigtimedwait, [USR1], -1),
          ('ValueError', 'timeout must be non-negative'))
signal.pthread_sigmask(signal.SIG_SETMASK, ())

# --- other threads
seen.clear()
signal.pthread_kill(threading.get_ident(), USR1)
check('pthread_kill', seen, [USR1])
check('of no signal', signal.pthread_kill(threading.get_ident(), 0), None)


def blocks_all():
    got.append(signal.pthread_sigmask(signal.SIG_BLOCK, signal.valid_signals()))
    signal.raise_signal(USR1)
    got.append(USR1 in signal.sigpending())
    got.append(signal.sigwait([USR1]))


got.clear()
seen.clear()
worker = threading.Thread(target=blocks_all)
worker.start()
worker.join(20)
check("a thread's own mask", (got, seen), ([set(), True, USR1], []))
check("is not the main thread's", signal.pthread_sigmask(signal.SIG_BLOCK, ()), set())

# --- how a program ends
check('an alarm nobody handles', child('signal.alarm(1); time.sleep(20); print(1)'),
      ('', -ALRM))
check('a blocked signal that ends the program', child('''
signal.pthread_sigmask(signal.SIG_BLOCK, [signal.SIGTERM])
print("ready", flush=True)
time.sleep(1); print(signal.sigpending() == {signal.SIGTERM}, flush=True)
signal.pthread_sigmask(signal.SIG_UNBLOCK, [signal.SIGTERM]); print("not run")''',
                                                      number=signal.SIGTERM),
      ('True\n', -signal.SIGTERM))
check('sigwait for one that would end it', child('''
signal.pthread_sigmask(signal.SIG_BLOCK, [signal.SIGTERM, signal.SIGINT])
print("ready", flush=True)
print(signal.sigwait([signal.SIGTERM, signal.SIGINT]) == signal.SIGTERM)''',
                                                  number=signal.SIGTERM),
      ('True\n', 0))
signal.pthread_sigmask(signal.SIG_BLOCK, [signal.SIGTERM])
with subprocess.Popen(['/bin/sleep', '2']) as process:
    time.sleep(0.5)
    process.terminate()
check('a child has the mask of its parent', process.returncode, 0)
if sys.platform == 'linux':
    # Elsewhere ./grail has no way to learn it.
    check('a Python child knows that mask', child(
        'print(signal.pthread_sigmask(signal.SIG_BLOCK, ()) == {signal.SIGTERM})'),
          ('True\n', 0))
signal.pthread_sigmask(signal.SIG_SETMASK, ())
check('two that are ignored', [signal.getsignal(each) for each in (signal.SIGPIPE, signal.SIGXFSZ)],
      [signal.SIG_IGN] * 2)

print('%d checks, %d failed' % (checks, failed))
sys.exit(bool(failed))
