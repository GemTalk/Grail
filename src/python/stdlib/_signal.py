# GRAIL _signal -- the stand-in for CPython's C module of that name.
#
# A program that ./grail runs has the process to itself, and the signals sent to
# it are the program's: signal() has the system tell Grail of the ones it sets a
# handler for, and the handler runs between two bytecodes of what the program is
# doing (src/c/signal, PyProcessSignals).  ./grail itself sees to SIGINT, which
# raises KeyboardInterrupt, and to SIGHUP and SIGTERM, which end the program.
#
# In any other session the process is the gem's, and so are its signals: SIGUSR1
# prints its stack, SIGTERM shuts it down, SIGALRM is ignored.  Registration is
# accepted there and remembered for the session, so getsignal round-trips, and
# the one signal that is delivered is the one Python raises itself.
#
# raise_signal() runs the handler before it returns in either, as CPython's
# raise(3) followed by PyErr_CheckSignals does.  A signal that arrives or is
# raised on another thread has its handler run by the main thread, when it is
# next back from a wait or releases a lock (_thread's ___runPendingSignals___).
#
# signal.py is CPython's own, vendored verbatim: it star-imports this module
# and converts the integers to the Signals / Handlers IntEnums anyio imports.
#
# The timers (alarm, setitimer), pause, and the calls that block signals and
# wait for them work where the process is the program's.  Elsewhere they raise
# NotImplementedError: an alarm that never comes leaves the program waiting.
#
# The thread that runs Smalltalk runs every Python thread, and its signal mask
# is the VM's business.  So each Python thread's is kept here or, for the main
# thread's, in the library, which then only notes a signal that arrives.

from sys import platform as _platform

# The numbers Darwin and Linux share.  SIGIOT is SIGABRT's alias.
SIGHUP = 1
SIGINT = 2
SIGQUIT = 3
SIGILL = 4
SIGTRAP = 5
SIGABRT = 6
SIGIOT = 6
SIGFPE = 8
SIGKILL = 9
SIGSEGV = 11
SIGPIPE = 13
SIGALRM = 14
SIGTERM = 15
SIGTTIN = 21
SIGTTOU = 22
SIGXCPU = 24
SIGXFSZ = 25
SIGVTALRM = 26
SIGPROF = 27
SIGWINCH = 28

# The ones each numbers its own way, as Popen.send_signal hands them to the
# system.  There was one table, Darwin's, so on Linux a SIGUSR1 was sent as 30,
# SIGPWR (#3628).
if _platform == 'linux':
    SIGBUS = 7
    SIGUSR1 = 10
    SIGUSR2 = 12
    SIGSTKFLT = 16
    SIGCHLD = 17
    SIGCLD = 17
    SIGCONT = 18
    SIGSTOP = 19
    SIGTSTP = 20
    SIGURG = 23
    SIGIO = 29
    SIGPOLL = 29
    SIGPWR = 30
    SIGSYS = 31
    SIGRTMIN = 34
    SIGRTMAX = 64
    NSIG = 65
    # glibc keeps these two for its threads: they are in no set, and
    # sigaction(2) and raise(3) refuse them.
    _RESERVED = frozenset((32, 33))
    # The signals whose default action (SIG_DFL) discards them; every other
    # signal's ends or stops the process.
    _DISCARDED_BY_DEFAULT = frozenset((SIGCHLD, SIGCONT, SIGURG, SIGWINCH))
else:
    SIGEMT = 7
    SIGBUS = 10
    SIGSYS = 12
    SIGURG = 16
    SIGSTOP = 17
    SIGTSTP = 18
    SIGCONT = 19
    SIGCHLD = 20
    SIGIO = 23
    SIGINFO = 29
    SIGUSR1 = 30
    SIGUSR2 = 31
    NSIG = 32
    _RESERVED = frozenset()
    _DISCARDED_BY_DEFAULT = frozenset(
        (SIGCHLD, SIGCONT, SIGURG, SIGIO, SIGWINCH, SIGINFO))

# The ones whose default action stops the process.
_STOP_BY_DEFAULT = frozenset((SIGSTOP, SIGTSTP, SIGTTIN, SIGTTOU))

SIG_DFL = 0
SIG_IGN = 1

ITIMER_REAL = 0
ITIMER_VIRTUAL = 1
ITIMER_PROF = 2

if _platform == 'linux':
    SIG_BLOCK = 0
    SIG_UNBLOCK = 1
    SIG_SETMASK = 2
else:
    SIG_BLOCK = 1
    SIG_UNBLOCK = 2
    SIG_SETMASK = 3

# The ones CPython ignores as it starts: a write to a closed pipe is an error.
_IGNORED_AT_START = frozenset((SIGPIPE, SIGXFSZ))

import _thread
from operator import index as _index
from _grail_session import SessionDict as _SessionDict

# The handlers this session has set, by number.  CPython's table belongs to
# the process; this one belongs to the session.  It cannot be a plain dict:
# _signal is deployed, so its module body ran once, in the installing
# session, and a dict it made is database state -- a handler set before a
# commit was what every later session's getsignal answered.  A number this
# session has not set has the handler CPython starts with (_handler).
_handlers = _SessionDict("_signal._handlers")

# By thread identifier, for a thread other than the main one that has asked:
# the signals it has blocked, and the ones of them sent to it meanwhile.
_thread_masks = _SessionDict("_signal._thread_masks")

# 'handlers' has how many handlers have run in this session (pause).
_counts = _SessionDict("_signal._counts")


def _handler(signalnum):
    """The handler for signalnum: the one this session set, else the one
    CPython installs at startup -- default_int_handler for SIGINT, SIG_DFL
    for every other signal, and SIG_IGN for one the caller left ignored and
    for SIGPIPE and SIGXFSZ."""
    handler = _handlers.get(signalnum)
    if handler is not None:
        return handler
    if signalnum in _IGNORED_AT_START or _thread.___isIgnoredAtStart___(signalnum):
        return SIG_IGN
    return default_int_handler if signalnum == SIGINT else SIG_DFL


def _signal_number(signalnum):
    """signalnum as an int in 1..NSIG-1, refused as Modules/signalmodule.c
    refuses one outside it."""
    signalnum = _index(signalnum)
    if signalnum < 1 or signalnum >= NSIG:
        raise ValueError("signal number out of range")
    return signalnum


def signal(signalnum, handler):
    signalnum = _signal_number(signalnum)
    if not callable(handler) and handler not in (SIG_IGN, SIG_DFL):
        raise TypeError("signal handler must be signal.SIG_IGN, "
                        "signal.SIG_DFL, or a callable object")
    # sigaction(2) refuses these, and CPython reports its errno.
    if signalnum in (SIGKILL, SIGSTOP) or signalnum in _RESERVED:
        raise OSError(22, 'Invalid argument')
    old = _handler(signalnum)
    _handlers[signalnum] = handler
    # Nothing happens there for a signal the VM needs for itself: SIGSEGV and
    # the other faults, and SIGUSR2 on Darwin.
    if callable(handler):
        _thread.___setSignal___(signalnum, 'catch')
    elif handler == SIG_IGN:
        _thread.___setSignal___(signalnum, 'ignore')
    elif signalnum in _DISCARDED_BY_DEFAULT or signalnum in _STOP_BY_DEFAULT:
        _thread.___setSignal___(signalnum, 'restore')
    else:
        _thread.___setSignal___(signalnum, 'end')
    return old


def getsignal(signalnum):
    return _handler(_signal_number(signalnum))


def raise_signal(signalnum, /):
    """Send signalnum to this process, and run its handler before returning.

    What CPython's raise(3) followed by PyErr_CheckSignals does: raise(3)
    refuses a number it does not know (EINVAL) and takes 0, the null signal,
    as nothing; the C handler writes the number to the wakeup fd; the Python
    handler then runs with the number and the caller's frame, and whatever
    it raises comes out of raise_signal.  SIG_IGN runs nothing, nor does
    SIG_DFL for a signal whose default action discards it.

    SIG_DFL for a signal whose default action ends the process ends it, where
    the process is the program's.  Refused, with NotImplementedError, where it
    is a gem that runs more than this program, and for a signal whose default
    action stops the process.

    From a thread other than the main one it returns at once, and the main
    thread runs the handler (_run_pending)."""
    signalnum = _index(signalnum)
    if not -2**31 <= signalnum < 2**31:
        raise OverflowError("Python int too large to convert to C int")
    if signalnum == 0:
        return None
    if signalnum < 0 or signalnum >= NSIG or signalnum in _RESERVED:
        raise OSError(22, 'Invalid argument')
    handler = _handler(signalnum)
    if not callable(handler):
        if handler != SIG_IGN and _is_blocked(signalnum):
            return None
        if handler == SIG_IGN or signalnum in _DISCARDED_BY_DEFAULT:
            return None
        if signalnum not in _STOP_BY_DEFAULT:
            _thread.___endProgramBy___(signalnum)
        raise NotImplementedError(
            "signal %d's default action would end or stop the process, "
            "which in Grail is the gem; raise_signal does not deliver it"
            % signalnum)
    if _is_blocked(signalnum):
        return
    _write_wakeup_fd(signalnum)
    if not _on_main_thread():
        _thread.___postSignal___(signalnum)
        return
    import sys
    try:
        frame = sys._getframe(1)
    except ValueError:
        frame = None
    _note_handler()
    handler(signalnum, frame)


def ___arrived___(signalnum):
    """Grail calls this on the main thread for a signal the system has sent.
    True asks it to do what default_int_handler does."""
    handler = _handler(signalnum)
    if not callable(handler):
        return
    _write_wakeup_fd(signalnum)
    _note_handler()
    if handler is default_int_handler:
        return True
    import sys
    try:
        frame = sys._getframe(1)
    except ValueError:
        frame = None
    handler(signalnum, frame)


def _run_pending():
    """Run, on the main thread, the handlers of the signals other threads have
    raised, lowest number first.  One raised twice before this runs its handler
    once.  An exception from a handler leaves the rest for the next time."""
    import sys
    while (signalnum := _thread.___takePendingSignal___()) is not None:
        handler = _handler(signalnum)
        if callable(handler):
            try:
                frame = sys._getframe(1)
            except ValueError:
                frame = None
            _note_handler()
            handler(signalnum, frame)


def _interrupt_main(signum=2):
    """_thread.interrupt_main: simulate the signal's arrival, which runs its
    handler if Python has one for it and is nothing otherwise.  From another
    thread, the main thread runs it, as for raise_signal."""
    signum = _index(signum)
    if not 0 < signum < NSIG:
        raise ValueError("signal number out of range")
    if callable(_handler(signum)):
        raise_signal(signum)


def _on_main_thread():
    import threading
    from _thread import get_ident
    return get_ident() == threading.main_thread().ident


def _write_wakeup_fd(signalnum):
    """trip_signal's write of the number to the wakeup fd.  A failed write is
    reported to sys.unraisablehook, as CPython reports it, unless it is a
    full buffer and set_wakeup_fd said not to warn of one."""
    if _wakeup_fd == -1:
        return
    import os
    try:
        os.write(_wakeup_fd, bytes((signalnum,)))
    except OSError as exc:
        if _warn_on_full_buffer or not isinstance(exc, BlockingIOError):
            _write_unraisable(
                exc,
                'Exception ignored while trying to write to the signal wakeup fd')


def _write_unraisable(exc, err_msg):
    """PyErr_FormatUnraisable: hand exc to whatever sys.unraisablehook is now
    (test.support.catch_unraisable_exception replaces it).  A failing hook is
    swallowed; there is no one left to report to."""
    import sys
    sys.___writeUnraisable___(exc, err_msg)


def _note_handler():
    _counts['handlers'] = _counts.get('handlers', 0) + 1


def _process_call(function, name, *args):
    """PyProcessSignals' call name, for signal.function."""
    answer = _thread.___processSignals___(name, args)
    if answer is None:
        raise NotImplementedError(
            "signal.%s needs the signals of the process, which here are the "
            "database session's; it works in a program that ./grail runs"
            % function)
    return answer


def _c_int(value):
    value = _index(value)
    if value > 2**31 - 1:
        raise OverflowError("signed integer is greater than maximum")
    if value < -2**31:
        raise OverflowError("signed integer is less than minimum")
    return value


def _sleep(seconds):
    """Let other threads run and signals in."""
    import time
    time.sleep(seconds)


def _until(ready, seconds=None):
    """What ready() answers once that is true, or None after so many seconds."""
    from time import monotonic
    end = None if seconds is None else monotonic() + seconds
    pause = 0.001
    while not (answer := ready()):
        if end is not None:
            left = end - monotonic()
            if left <= 0:
                return None
            pause = min(pause, left)
        _sleep(pause)
        pause = min(pause * 2, 0.016)
    return answer


def pause():
    _process_call('pause', 'pending')
    before = _counts.get('handlers', 0)
    _until(lambda: _counts.get('handlers', 0) != before)


class ItimerError(OSError):
    pass

ItimerError.__module__ = 'signal'


def _default_ends_it(signalnum):
    """The program is about to have signalnum sent to it.  Where it has set no
    handler the process still has the gem's, and the default action is due."""
    if _handler(signalnum) == SIG_DFL and not (
            signalnum in _DISCARDED_BY_DEFAULT or signalnum in _STOP_BY_DEFAULT):
        _thread.___setSignal___(signalnum, 'end')


def alarm(seconds, /):
    seconds = _c_int(seconds)
    _process_call('alarm', 'pending')
    if seconds:
        _default_ends_it(SIGALRM)
    return _process_call('alarm', 'alarm', seconds % 2**32)


def _timeval(seconds):
    """seconds as a struct timeval's two fields, rounded up (timeval_from_double)."""
    if isinstance(seconds, float):
        if seconds != seconds:
            raise ValueError("Invalid value NaN (not a number)")
        if not -2.0**63 <= seconds * 1e9 < 2.0**63:
            raise OverflowError("timestamp out of range for C PyTime_t")
        from math import ceil
        ns = ceil(seconds * 1e9)
    else:
        try:
            ns = _index(seconds) * 10**9
        except TypeError:
            raise TypeError("'%s' object cannot be interpreted as an integer "
                            "or float" % type(seconds).__name__) from None
        if not -2**63 <= ns < 2**63:
            raise OverflowError("timestamp out of range for C PyTime_t")
    return divmod(-(-ns // 1000), 10**6)


def _itimer(function, which, *times):
    answer = _process_call(function, 'timer', which, *times)
    if isinstance(answer, int):
        import os
        raise ItimerError(answer, os.strerror(answer))
    return (answer[0] + answer[1] / 1000000.0, answer[2] + answer[3] / 1000000.0)


def setitimer(which, seconds, interval=0.0, /):
    which = _c_int(which)
    times = _timeval(seconds) + _timeval(interval)
    _process_call('setitimer', 'pending')
    if which in (ITIMER_REAL, ITIMER_VIRTUAL, ITIMER_PROF) and any(times):
        _default_ends_it((SIGALRM, SIGVTALRM, SIGPROF)[which])
    return _itimer('setitimer', which, *times)


def getitimer(which, /):
    return _itimer('getitimer', _c_int(which))


def siginterrupt(signalnum, flag, /):
    """Nothing to do: a call that waits looks for a signal itself here, and is
    never restarted by the system."""
    _c_int(flag)
    signalnum = _signal_number(_c_int(signalnum))
    if signalnum in (SIGKILL, SIGSTOP) or signalnum in _RESERVED:
        raise OSError(22, 'Invalid argument')


def _sigset(sigset):
    """The numbers in sigset (_Py_Sigset_Converter)."""
    numbers = set()
    for each in sigset:
        number = _index(each)
        if not -2**63 <= number < 2**63:
            number = -1
        if number <= 0 or number >= NSIG:
            raise ValueError("signal number %d out of range [1; %d]"
                             % (number, NSIG - 1))
        if number in _RESERVED:
            import warnings
            warnings.warn("invalid signal number %d, please use "
                          "valid_signals()" % number, RuntimeWarning, 1)
        else:
            numbers.add(number)
    return numbers


def _bits(numbers):
    bits = 0
    for number in numbers:
        bits |= 1 << (number - 1)
    return bits


def _numbers(bits):
    return {number for number in range(1, NSIG) if bits >> (number - 1) & 1}


def _main_mask():
    """What the main thread has blocked, or None where signals are not the
    program's."""
    bits = _thread.___processSignals___('blocked', ())
    return None if bits is None else set(bits)


def _mask_of(ident):
    """A thread's blocked signals, and those that wait for it: not the main
    thread's.  A thread starts with the mask of the one that starts it, which is
    taken to be the main one."""
    found = _thread_masks.get(ident)
    if found is None:
        found = _thread_masks[ident] = (_main_mask() or set(), set())
    return found


def _is_blocked(signalnum):
    """Whether the calling thread has signalnum blocked; then it waits for it."""
    if not _main_mask() and not _thread_masks:
        return False
    if _on_main_thread():
        if signalnum not in _main_mask():
            return False
        _process_call('raise_signal', 'raise', signalnum)
        return True
    mask, pending = _mask_of(_thread.get_ident())
    if signalnum not in mask:
        return False
    pending.add(signalnum)
    return True


def _take_hold(numbers):
    """See to it that Grail is told of each of numbers, which are to wait: the
    gem acts on some that the program has no handler for."""
    for number in numbers:
        if _handler(number) == SIG_DFL and number not in _STOP_BY_DEFAULT:
            _thread.___setSignal___(
                number, 'catch' if number in _DISCARDED_BY_DEFAULT else 'end')


def _change(how, old, numbers):
    if how == SIG_BLOCK:
        return old | numbers
    if how == SIG_UNBLOCK:
        return old - numbers
    if how == SIG_SETMASK:
        return set(numbers)
    raise OSError(22, 'Invalid argument')


def pthread_sigmask(how, mask, /):
    how = _c_int(how)
    numbers = _sigset(mask) - {SIGKILL, SIGSTOP}
    _process_call('pthread_sigmask', 'pending')
    if _on_main_thread():
        old = _main_mask()
        new = _change(how, old, numbers)
        _take_hold(new - old)
        _process_call('pthread_sigmask', 'mask', _bits(new))
        # The handlers of those that waited run before this returns.
        _thread.___processSignals___('deliver', ())
        return old
    ident = _thread.get_ident()
    old, pending = _mask_of(ident)
    new = _change(how, old, numbers)
    _thread_masks[ident] = (new, pending & new)
    for number in sorted(pending - new):
        raise_signal(number)
    return old


def sigpending():
    pending = _numbers(_process_call('sigpending', 'pending'))
    if not _on_main_thread():
        mask, own = _mask_of(_thread.get_ident())
        pending = (pending & mask) | own
    return pending


def _sigwait(function, sigset, seconds=None):
    """The one of sigset that arrives first, or None after so many seconds.
    The main thread need not have blocked them: they do not reach a handler
    while it waits for them here."""
    numbers = _sigset(sigset)
    bits = _bits(numbers)
    _process_call(function, 'pending')
    _take_hold(numbers)
    if not _on_main_thread():
        own = _mask_of(_thread.get_ident())[1]
        def take():
            for number in sorted(own & numbers):
                own.remove(number)
                return number
            return _process_call(function, 'takeOneOf',
                                 bits & _process_call(function, 'pending'))
        return _until(take, seconds)
    old = _process_call(function, 'mask', _bits(_main_mask() | numbers))
    try:
        return _until(lambda: _process_call(function, 'takeOneOf', bits), seconds)
    finally:
        _process_call(function, 'mask', old)


def sigwait(sigset, /):
    return _sigwait('sigwait', sigset)


if _platform == 'linux':
    struct_siginfo = _thread.___structSiginfo___()

    def _siginfo(signalnum):
        return struct_siginfo((signalnum,) + tuple(
            _process_call('sigwaitinfo', 'info', signalnum, which)
            for which in range(6)))

    def sigwaitinfo(sigset, /):
        return _siginfo(_sigwait('sigwaitinfo', sigset))

    def sigtimedwait(sigset, timeout, /):
        seconds, microseconds = _timeval(timeout)
        if seconds < 0:
            raise ValueError("timeout must be non-negative")
        signalnum = _sigwait('sigtimedwait', sigset,
                             seconds + microseconds / 1000000.0)
        return None if signalnum is None else _siginfo(signalnum)


def pthread_kill(thread_id, signalnum, /):
    """Every thread's handlers run on the main one, as in CPython, so which
    thread it is matters only if that has the signal blocked."""
    thread_id = _index(thread_id)
    signalnum = _c_int(signalnum)
    import sys
    sys.audit("signal.pthread_kill", thread_id, signalnum)
    import threading
    if not any(each.ident == thread_id for each in threading.enumerate()):
        raise ProcessLookupError(3, 'No such process')
    if signalnum < 0 or signalnum >= NSIG or signalnum in _RESERVED:
        raise OSError(22, 'Invalid argument')
    if signalnum == 0:
        return
    if thread_id != threading.main_thread().ident:
        if thread_id in _thread_masks or _main_mask():
            mask, pending = _mask_of(thread_id)
            if signalnum in mask:
                pending.add(signalnum)
                return
    elif signalnum in (_main_mask() or ()):
        _process_call('pthread_kill', 'raise', signalnum)
        return
    raise_signal(signalnum)


def default_int_handler(signum, frame):
    raise KeyboardInterrupt


# What strsignal(3) answers, as glibc words it; Darwin's adds the number
# (``Interrupt: 2'').  The text is the platform's in CPython too.
_DESCRIPTIONS = {
    SIGHUP: 'Hangup', SIGINT: 'Interrupt', SIGQUIT: 'Quit',
    SIGILL: 'Illegal instruction', SIGTRAP: 'Trace/breakpoint trap',
    SIGABRT: 'Aborted', SIGFPE: 'Floating point exception',
    SIGKILL: 'Killed', SIGBUS: 'Bus error', SIGSEGV: 'Segmentation fault',
    SIGSYS: 'Bad system call', SIGPIPE: 'Broken pipe', SIGALRM: 'Alarm clock',
    SIGTERM: 'Terminated', SIGURG: 'Urgent I/O condition',
    SIGSTOP: 'Stopped (signal)', SIGTSTP: 'Stopped', SIGCONT: 'Continued',
    SIGCHLD: 'Child exited', SIGTTIN: 'Stopped (tty input)',
    SIGTTOU: 'Stopped (tty output)', SIGIO: 'I/O possible',
    SIGXCPU: 'CPU time limit exceeded', SIGXFSZ: 'File size limit exceeded',
    SIGVTALRM: 'Virtual timer expired', SIGPROF: 'Profiling timer expired',
    SIGWINCH: 'Window changed',
    SIGUSR1: 'User defined signal 1', SIGUSR2: 'User defined signal 2',
}
if _platform == 'linux':
    _DESCRIPTIONS[SIGSTKFLT] = 'Stack fault'
    _DESCRIPTIONS[SIGPWR] = 'Power failure'
    for _number in range(SIGRTMIN, SIGRTMAX + 1):
        _DESCRIPTIONS[_number] = 'Real-time signal %d' % (_number - SIGRTMIN)
    del _number
else:
    _DESCRIPTIONS[SIGEMT] = 'EMT trap'
    _DESCRIPTIONS[SIGINFO] = 'Information request'


def strsignal(signalnum):
    return _DESCRIPTIONS.get(_signal_number(signalnum))


_wakeup_fd = -1
_warn_on_full_buffer = True


def set_wakeup_fd(fd, /, *, warn_on_full_buffer=True):
    """The descriptor raise_signal writes a signal's number to, answering the
    one it replaces; -1 for none.  As CPython does, a descriptor that is not
    open is an OSError, and a blocking one a ValueError."""
    global _wakeup_fd, _warn_on_full_buffer
    fd = _index(fd)
    if fd != -1:
        import os
        os.fstat(fd)
        if os.get_blocking(fd):
            raise ValueError("the fd %d must be in non-blocking mode" % fd)
    old, _wakeup_fd = _wakeup_fd, fd
    _thread.___setSignal___(0, 'note')
    _warn_on_full_buffer = bool(warn_on_full_buffer)
    return old


def valid_signals():
    return set(range(1, NSIG)) - _RESERVED


# CPython's _signal functions are built-in, so test_signal's
# test_functions_module_attr passes them by; Grail's are Python functions, and
# a routine that is not built-in must name signal -- where pydoc shows it -- as
# its module.
for _function in (signal, getsignal, raise_signal, pause, alarm, setitimer,
                  getitimer, siginterrupt, pthread_sigmask, sigpending, sigwait,
                  pthread_kill,
                  default_int_handler, strsignal, valid_signals, set_wakeup_fd):
    _function.__module__ = 'signal'
if _platform == 'linux':
    sigwaitinfo.__module__ = sigtimedwait.__module__ = 'signal'
del _function
