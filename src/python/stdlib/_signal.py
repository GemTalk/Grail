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
# pthread_sigmask / sigpending / sigwait are deliberately absent, so signal.py
# defines no Sigmasks enum -- the shape CPython has on a platform without them.
# alarm is absent too, as it is on Windows: nothing would deliver SIGALRM's
# handler to the main thread.  It was a no-op answering 0, so code that asked
# hasattr(signal, 'alarm') armed an alarm that never fired and waited for it:
# test_socket's sendall-interrupted tests block forever on a full socket.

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


def _handler(signalnum):
    """The handler for signalnum: the one this session set, else the one
    CPython installs at startup -- default_int_handler for SIGINT, SIG_DFL
    for every other signal, and SIG_IGN for one the caller left ignored."""
    handler = _handlers.get(signalnum)
    if handler is not None:
        return handler
    if _thread.___isIgnoredAtStart___(signalnum):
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
        if handler == SIG_IGN or signalnum in _DISCARDED_BY_DEFAULT:
            return None
        if signalnum not in _STOP_BY_DEFAULT:
            _thread.___endProgramBy___(signalnum)
        raise NotImplementedError(
            "signal %d's default action would end or stop the process, "
            "which in Grail is the gem; raise_signal does not deliver it"
            % signalnum)
    _write_wakeup_fd(signalnum)
    if not _on_main_thread():
        _thread.___postSignal___(signalnum)
        return
    import sys
    try:
        frame = sys._getframe(1)
    except ValueError:
        frame = None
    handler(signalnum, frame)


def ___arrived___(signalnum):
    """Grail calls this on the main thread for a signal the system has sent.
    True asks it to do what default_int_handler does."""
    handler = _handler(signalnum)
    if not callable(handler):
        return
    _write_wakeup_fd(signalnum)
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


def pause():
    raise NotImplementedError("signal.pause is not supported in Grail")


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
for _function in (signal, getsignal, raise_signal, pause,
                  default_int_handler, strsignal, valid_signals, set_wakeup_fd):
    _function.__module__ = 'signal'
del _function
