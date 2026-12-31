# Grail ``threading`` — built on the native ``_thread`` module (GsProcess +
# Semaphore), the same layering CPython uses.
#
# A gem is single-OS-threaded, so these are cooperative/interleaved green
# threads: concurrent but never parallel (much like CPython threads under the
# GIL).  That is enough for I/O-bound concurrency — e.g. a threaded dev server
# whose request handlers block on sockets and yield — but CPU-bound work won't
# run in parallel.  For true parallelism use separate gems (GsExternalSession),
# which is the ``multiprocessing`` story, not this one.
#
# The locks are real (Semaphore-backed) now that threads actually run
# concurrently; the previous no-op Lock would have been a correctness gap.
#
# The ``_thread`` primitives are bound once, at module level, as CPython's
# threading binds them (``get_ident = _thread.get_ident``), and the Thread and
# RLock methods call those names.  They used to be module-level functions that
# ran ``import _thread`` on every call, because inside a class method the name
# ``_thread`` once resolved to the ``_thread`` *class* rather than the module
# instance.  An import inside a function costs about 7 us, so get_ident() cost
# 8 us against 0.9 for ``_thread.get_ident()``, and an RLock acquire and
# release, which call it twice, cost 51 us (#3378).

import _thread
from time import monotonic as _monotonic
from _grail_session import SessionDict

TIMEOUT_MAX = 600.0


_new_lock = _thread.allocate_lock
_spawn = _thread.start_new_thread
get_ident = _thread.get_ident
_get_main_thread_ident = _thread._get_main_thread_ident
_LockType = _thread.LockType
_CRLock = _thread.RLock


def allocate_lock():
    return _new_lock()


# ``threading.Lock`` is ``_thread``'s lock type, as in CPython 3.13 and later:
# ``threading.Lock()`` makes one and ``isinstance(x, threading.Lock)`` asks
# whether x is one.
Lock = _LockType


# GRAIL ADAPTATION: CPython's pure-Python RLock is ``class _RLock``, and
# ``threading.RLock`` is a factory answering ``_thread.RLock``.  Grail's class
# keeps the name RLock it had before (#3390): a database holds instances of it
# (webbrowser's module lock and mock's NonCallableMock._lock until those are
# redeployed, and any an application committed), a class the source stops
# defining is refused at import while instances of it remain, and GemStone
# cannot rename a class.  So the class statement keeps the name, _RLock and
# _PyRLock are the class, and the factory is bound over the name RLock below
# it.  Only the class's own __name__ still reads 'RLock'.
class RLock:
    """A reentrant lock: the owning thread may acquire it repeatedly, and must
    release it the same number of times.  Built over a non-reentrant
    ``_thread`` lock with owner/count bookkeeping.  CPython's pure-Python
    RLock, which RLock() answers only when _thread has none."""

    def __init__(self):
        self._block = _new_lock()
        self._owner = None
        self._count = 0

    def acquire(self, blocking=True, timeout=-1):
        me = get_ident()
        if self._owner == me:
            self._count += 1
            return True
        acquired = self._block.acquire(blocking, timeout)
        if acquired:
            self._owner = me
            self._count = 1
        return acquired

    def release(self):
        if self._owner != get_ident():
            raise RuntimeError("cannot release un-acquired lock")
        self._count -= 1
        if self._count == 0:
            self._owner = None
            self._block.release()

    def _is_owned(self):
        # CPython's private predicate; Condition and test_contextlib use it.
        return self._owner == get_ident()

    # Condition.wait's hooks, as CPython's RLock has them: release EVERY level
    # of a recursive hold while waiting, and restore it afterwards.  Without
    # them Condition would fall back to one release(), and a waiter holding
    # the lock twice would wait while still holding it.
    def _release_save(self):
        if self._count == 0:
            raise RuntimeError("cannot release un-acquired lock")
        state = (self._count, self._owner)
        self._count = 0
        self._owner = None
        self._block.release()
        return state

    def _acquire_restore(self, state):
        self._block.acquire()
        self._count, self._owner = state

    def __enter__(self):
        return self.acquire()

    def __exit__(self, exc_type, exc_val, exc_tb):
        self.release()
        return None


_RLock = RLock
_PyRLock = RLock


# Not ``def RLock``: a module-level def is a method of the module, so it would
# be what every read of the name finds, the two lines above included.  And
# kept: a module function is called through its name, so deleting it would
# leave RLock with nothing to call.
def _rlock_factory(*args, **kwargs):
    """Factory function that returns a new reentrant lock.

    A reentrant lock must be released by the thread that acquired it. Once a
    thread has acquired a reentrant lock, the same thread may acquire it again
    without blocking; the thread must release it once for each time it has
    acquired it.

    """
    # CPython's factory, word for word: it answers ``_thread.RLock``, whose
    # private methods (_is_owned, _release_save, _acquire_restore) Condition
    # uses.  The Python class costs 22 us per acquire and release against 2
    # for _thread's (#3390).
    if args or kwargs:
        import warnings
        warnings.warn(
            'Passing arguments to RLock is deprecated and will be removed in 3.15',
            DeprecationWarning,
            stacklevel=2,
        )
    if _CRLock is None:
        return _PyRLock(*args, **kwargs)
    return _CRLock(*args, **kwargs)


_rlock_factory.__name__ = _rlock_factory.__qualname__ = 'RLock'
RLock = _rlock_factory


class Thread:
    """A thread of control, run on a GsProcess.  Mirrors the
    ``threading.Thread`` API enough for ``socketserver.ThreadingMixIn`` and
    background workers: target/args/kwargs, start/run/join/is_alive, daemon."""

    def __init__(self, group=None, target=None, name=None, args=(),
                 kwargs=None, *, daemon=None, context=None):
        # CPython's signature.  The parameter used to be ``kwds``, after a
        # Grail limitation -- a parameter literally named ``kwargs'' acting
        # as a ``**kwargs'' catch-all -- that no longer reproduces, so
        # ``Thread(target=f, kwargs={...})'' was a TypeError for nothing.
        self._target = target
        self._args = args
        self._kwargs = kwargs if kwargs is not None else {}
        self.name = name if name is not None else "Thread"
        self.daemon = bool(daemon)
        # 3.14's ``context=``: the contextvars.Context the thread's activity
        # runs in.  Passing one explicitly is how a caller gets a thread with a
        # KNOWN context rather than whatever sys.flags.thread_inherit_context
        # would give it -- test_decimal's threading test passes an empty
        # Context() for exactly that reason.  None keeps the previous
        # behaviour: run in whatever context is current when the thread runs.
        self._context = context
        self.ident = None
        self._alive = False
        # A lock held for the thread's lifetime: acquired before start, released
        # when run() finishes, so join() can block on it.
        self._done = _new_lock()
        self._done.acquire()

    def start(self):
        self._alive = True
        # Into _limbo first: start() returns before the thread necessarily
        # runs, and active_count() must already count it in that window --
        # which is the whole reason CPython has a second dict here.
        _limbo[self] = self
        try:
            _spawn(self._bootstrap, ())
        except Exception:
            del _limbo[self]
            self._alive = False
            raise

    def _bootstrap(self):
        self.ident = get_ident()
        _active[self.ident] = self
        _limbo.pop(self, None)
        try:
            # Around run(), not around the bookkeeping: a context is a scope for
            # the thread's WORK, and Context.run refuses re-entry, so holding it
            # open across the _active/_limbo updates would widen the window in
            # which another thread entering the same context object fails.
            try:
                if self._context is not None:
                    self._context.run(self.run)
                else:
                    self.run()
            except BaseException:
                # CPython's _bootstrap_inner: an exception that escapes run()
                # is REPORTED, through excepthook, and ends only this thread.
                # Letting it propagate ended the whole session instead -- the
                # GsProcess has no Python caller to catch it, so it reached
                # topaz as an unhandled error (test_pickle's
                # test_unpickle_module_race took the module's run with it).
                _invoke_excepthook(self)
        finally:
            self._alive = False
            # Identity-checked rather than a bare delete: an ident can be
            # reused once a GsProcess has gone, and removing the entry by name
            # alone would then unregister whoever holds it now.
            if _active.get(self.ident) is self:
                del _active[self.ident]
            # Unlisted before _done is released, as CPython deletes the thread
            # state before join() can return: the release can yield to the
            # joining thread, which then found this one still listed by
            # sys._current_exceptions and sys._current_frames.
            _thread._unlist_thread()
            self._done.release()

    def run(self):
        if self._target is not None:
            if self._kwargs:
                self._target(*self._args, **self._kwargs)
            else:
                self._target(*self._args)

    def join(self, timeout=None):
        if timeout is None:
            self._done.acquire()
        else:
            self._done.acquire(True, timeout)
        self._done.release()

    def is_alive(self):
        return self._alive

    def __repr__(self):
        return "<Thread(%s)>" % self.name


class ExceptHookArgs:
    """What excepthook is called with: CPython's structseq, as a plain class."""

    def __init__(self, exc_type, exc_value, exc_traceback, thread):
        self.exc_type = exc_type
        self.exc_value = exc_value
        self.exc_traceback = exc_traceback
        self.thread = thread


def excepthook(args):
    """Report an exception that escaped a thread's run(), as CPython does:
    ``Exception in thread NAME:'' and the traceback, on stderr.  SystemExit
    is silently ignored, which is also CPython's rule."""
    if args.exc_type is SystemExit:
        return
    import sys
    stderr = sys.stderr
    if stderr is None:
        return
    name = args.thread.name if args.thread is not None else get_ident()
    print("Exception in thread %s:" % (name,), file=stderr, flush=True)
    import traceback
    traceback.print_exception(args.exc_type, args.exc_value,
                              args.exc_traceback, file=stderr)
    stderr.flush()


__excepthook__ = excepthook


def _invoke_excepthook(thread):
    import sys
    exc_type, exc_value, exc_tb = sys.exc_info()
    hook = excepthook
    try:
        hook(ExceptHookArgs(exc_type, exc_value, exc_tb, thread))
    except BaseException:
        # A hook that raises must not take the session down either -- the
        # whole point of this path.  CPython falls back to sys.excepthook.
        try:
            sys.excepthook(*sys.exc_info())
        except BaseException:
            pass


class Event:
    """An event flag whose ``wait`` really waits: until ``set`` or the timeout.

    Each waiter parks on its own pre-acquired lock, as Barrier's do, and
    ``set`` releases every one of them.  A parked waiter yields, so the thread
    that will set the flag gets to run.

    ``wait`` used to answer the flag at once without waiting.  The thread
    starting a server then raced ahead of it: test_ssl's ThreadedEchoServer
    does ``self.start(threading.Event()); self.flag.wait()`` and then connects,
    and on Linux the server thread had not reached listen() yet, so every client
    connect failed (the Mac's scheduling happened to let it get there first).
    """

    def __init__(self):
        self._flag = False
        self._waiters = []

    def is_set(self):
        return self._flag

    def set(self):
        self._flag = True
        waiters = self._waiters
        self._waiters = []
        for w in waiters:
            w.release()

    def clear(self):
        self._flag = False

    def wait(self, timeout=None):
        if self._flag:
            return True
        own = _new_lock()
        own.acquire()               # pre-acquired, so the next acquire parks
        self._waiters.append(own)
        if timeout is None:
            own.acquire()           # parks until set() releases it
        elif not own.acquire(True, max(timeout, 0)):
            # Timed out.  A set() racing with this may already have taken
            # ``own'' off the list; releasing a lock nobody waits on is harmless.
            try:
                self._waiters.remove(own)
            except ValueError:
                pass
        return self._flag


class _MainThreadClass:
    name = "MainThread"
    daemon = False

    @property
    def ident(self):
        # Asked each time, where CPython keeps it from startup: the main
        # thread is not one GsProcess for the life of a session, and a kept
        # value was the identifier of whichever session ran this module's
        # body -- for a deployed threading, the installer's, so no session's
        # get_ident() matched it and signal.raise_signal refused to run a
        # handler on "another thread".
        return _get_main_thread_ident()

    def is_alive(self):
        return True

    def __repr__(self):
        return "<_MainThread(MainThread)>"


# The live-thread registry: what active_count() counts, what enumerate()
# lists, and where current_thread() looks the caller up.
#
# CPython guards these two dicts with a lock because its threads are
# pre-emptive.  Grail's are cooperative GsProcess green threads sharing one OS
# thread, and neither a dict store nor a dict delete yields, so a lock here
# would protect nothing.
#
# Each session has its own, as each CPython process does.  A deployed module's
# dict is database state, so a plain dict here was one registry for every
# session: a commit made while a thread ran stored that Thread in it, and every
# later session then listed it as alive.
#
# The main thread is in neither: its identifier is not fixed (see
# _MainThreadClass.ident), so it is not a key.  current_thread() falls back to
# it, and active_count() and enumerate() add it.
_active = SessionDict("threading._active")  # ident -> Thread, running
_limbo = SessionDict("threading._limbo")    # Thread -> Thread, not yet running

_MainThread = _MainThreadClass()


# threading's own exit hooks, which CPython runs from _shutdown() BEFORE the
# atexit module's -- concurrent.futures.thread registers its worker-draining
# _python_exit here at import.  Like atexit (see its docstring), Grail keeps the
# registry but has no shutdown event to fire it from; _shutdown() fires it for a
# caller who wants that deliberately.
_threading_atexits = []
_SHUTTING_DOWN = False


def _register_atexit(func, *arg, **kwargs):
    """CPython's private hook, as concurrent.futures uses it."""
    if _SHUTTING_DOWN:
        raise RuntimeError("can't register atexit after shutdown")
    _threading_atexits.append(lambda: func(*arg, **kwargs))


def _shutdown():
    global _SHUTTING_DOWN
    _SHUTTING_DOWN = True
    for atexit_call in reversed(_threading_atexits):
        atexit_call()


def current_thread():
    """The Thread the caller is running on.

    Answered the main thread unconditionally until the registry above existed,
    which made asgiref's ``current_thread() != self._work_thread'' guard say
    ``same thread'' everywhere, and left ``current_thread().ident'' -- which
    django's postgresql backend reads -- with nothing to read."""

    return _active.get(get_ident(), _MainThread)


def main_thread():
    return _MainThread


def active_count():
    """The number of Thread objects currently alive.

    Equal to the length of enumerate(), as CPython documents and as
    test.support.threading_helper.threading_setup() relies on."""

    return 1 + len(_active) + len(_limbo)


def enumerate():
    """Every Thread currently alive, the main thread included.

    Shadows the builtin of the same name for the rest of this module, exactly
    as CPython's threading does; nothing below needs the builtin."""

    return [_MainThread] + list(_active.values()) + list(_limbo.values())


# GRAIL ADAPTATION: CPython's threading.local is ``_thread._local``, a C type.
# Here the class statement is this one and ``_thread._local`` answers it: a
# database holds instances of threading.local (asgiref's, once it is deployed),
# and a class the source stops defining is refused at import while they remain.
# The work is _thread's.  Each method below runs for EVERY attribute read,
# store or delete, a subclass's own ``self.x`` included, so each is one call.
_local_new = _thread._local_new
_local_getattribute = _thread._local_getattribute
_local_setattr = _thread._local_setattr
_local_delattr = _thread._local_delattr


class local:
    """Thread-local data: what one thread stores here, no other thread sees.

    A subclass's __init__ runs in each thread that uses the object, on its
    first use there, with the arguments the object was made with."""

    def __new__(cls, /, *args, **kw):
        if cls.__init__ is object.__init__:
            if args or kw:
                raise TypeError("Initialization arguments are not supported")
            return _local_new(object.__new__(cls), None, None)
        return _local_new(object.__new__(cls), args, kw)

    def __getattribute__(self, name):
        return _local_getattribute(self, name)

    def __setattr__(self, name, value):
        _local_setattr(self, name, value)

    def __delattr__(self, name):
        _local_delattr(self, name)

    def __dir__(self):
        return [*{*object.__dir__(self), *self.__dict__}]


# Semaphore, BoundedSemaphore and Condition are CPython's (3.14), over the
# real locks above.  They were non-blocking stand-ins that raised where CPython
# waits -- "would block forever (Grail threads are cooperative)" -- which was
# wrong once threads ran: a waiter parks on a lock and yields, and the thread
# that will notify it gets to run.  concurrent.futures' ThreadPoolExecutor is
# what needed them (its idle semaphore and every Future's Condition).
# Deviation: the waiter queue is a list, not a deque, so importing threading
# does not pull in collections.

class Condition:
    """A condition variable: wait() releases the lock and parks until notify(),
    then re-acquires it."""

    def __init__(self, lock=None):
        if lock is None:
            lock = RLock()
        self._lock = lock
        self._waiters = []

    def acquire(self, *args):
        return self._lock.acquire(*args)

    def release(self):
        self._lock.release()

    def __enter__(self):
        return self._lock.__enter__()

    def __exit__(self, *args):
        return self._lock.__exit__(*args)

    def __repr__(self):
        return "<Condition(%s, %d)>" % (self._lock, len(self._waiters))

    def _release_save(self):
        release_save = getattr(self._lock, "_release_save", None)
        if release_save is not None:
            return release_save()
        self._lock.release()
        return None

    def _acquire_restore(self, state):
        acquire_restore = getattr(self._lock, "_acquire_restore", None)
        if acquire_restore is not None:
            acquire_restore(state)
        else:
            self._lock.acquire()

    def _is_owned(self):
        # As CPython: ask the lock when it can say (RLock), otherwise probe
        # it -- a lock we can take without blocking is not held by anyone.
        is_owned = getattr(self._lock, "_is_owned", None)
        if is_owned is not None:
            return is_owned()
        if self._lock.acquire(False):
            self._lock.release()
            return False
        return True

    def wait(self, timeout=None):
        if not self._is_owned():
            raise RuntimeError("cannot wait on un-acquired lock")
        waiter = _new_lock()
        waiter.acquire()
        self._waiters.append(waiter)
        saved_state = self._release_save()
        gotit = False
        try:
            if timeout is None:
                waiter.acquire()
                gotit = True
            elif timeout > 0:
                gotit = waiter.acquire(True, timeout)
            else:
                gotit = waiter.acquire(False)
            return gotit
        finally:
            self._acquire_restore(saved_state)
            if not gotit:
                try:
                    self._waiters.remove(waiter)
                except ValueError:
                    pass

    def wait_for(self, predicate, timeout=None):
        endtime = None
        waittime = timeout
        result = predicate()
        while not result:
            if waittime is not None:
                if endtime is None:
                    endtime = _monotonic() + waittime
                else:
                    waittime = endtime - _monotonic()
                    if waittime <= 0:
                        break
            self.wait(waittime)
            result = predicate()
        return result

    def notify(self, n=1):
        if not self._is_owned():
            raise RuntimeError("cannot notify on un-acquired lock")
        waiters = self._waiters
        while waiters and n > 0:
            waiter = waiters[0]
            try:
                waiter.release()
            except RuntimeError:
                pass
            else:
                n -= 1
            try:
                waiters.remove(waiter)
            except ValueError:
                pass

    def notify_all(self):
        self.notify(len(self._waiters))

    def notifyAll(self):
        self.notify_all()


class Semaphore:
    """A counter of permits: acquire() takes one, waiting while there are none;
    release() returns n and wakes up to n waiters."""

    def __init__(self, value=1):
        if value < 0:
            raise ValueError("semaphore initial value must be >= 0")
        self._cond = Condition(Lock())
        self._value = value

    def __repr__(self):
        return "<%s at %#x: value=%d>" % (type(self).__qualname__, id(self),
                                         self._value)

    def acquire(self, blocking=True, timeout=None):
        if not blocking and timeout is not None:
            raise ValueError("can't specify timeout for non-blocking acquire")
        rc = False
        endtime = None
        with self._cond:
            while self._value == 0:
                if not blocking:
                    break
                if timeout is not None:
                    if endtime is None:
                        endtime = _monotonic() + timeout
                    else:
                        timeout = endtime - _monotonic()
                        if timeout <= 0:
                            break
                self._cond.wait(timeout)
            else:
                self._value -= 1
                rc = True
        return rc

    def __enter__(self):
        return self.acquire()

    def release(self, n=1):
        if n < 1:
            raise ValueError("n must be one or more")
        with self._cond:
            self._value += n
            self._cond.notify(n)

    def __exit__(self, t, v, tb):
        self.release()


class BoundedSemaphore(Semaphore):
    """A Semaphore that refuses to be released above its initial value."""

    def __init__(self, value=1):
        Semaphore.__init__(self, value)
        self._initial_value = value

    def release(self, n=1):
        if n < 1:
            raise ValueError("n must be one or more")
        with self._cond:
            if self._value + n > self._initial_value:
                raise ValueError("Semaphore released too many times")
            self._value += n
            self._cond.notify(n)


class BrokenBarrierError(RuntimeError):
    """Raised by Barrier when the barrier is reset or aborted while a thread is
    waiting on it."""


class Barrier:
    """A rendezvous for a fixed number of threads: every ``wait`` blocks until
    ``parties`` of them have arrived, then all are released together.

    Built on the real (Semaphore-backed) locks rather than on Event, which does
    not block -- a barrier that returned immediately would defeat the point.
    The waiting is genuine: each waiter parks on its own pre-acquired lock and
    the last party to arrive releases them all.  Grail's threads are
    cooperative green threads, so a parked waiter yields and the others run,
    which is exactly the interleaving a barrier needs.

    Consequence worth stating: if fewer than ``parties`` threads ever arrive,
    the waiters park forever.  The ``timeout`` argument is accepted for API
    compatibility and NOT honoured -- the underlying lock acquire has no
    deadline -- so a miscounted barrier hangs rather than raising
    BrokenBarrierError.  CPython would time out.  Callers in the test suite
    always supply the full party count.
    """

    def __init__(self, parties, action=None, timeout=None):
        self.parties = parties
        self._action = action
        self._default_timeout = timeout
        self._mutex = _new_lock()
        self._count = 0
        self._waiters = []
        self.broken = False

    @property
    def n_waiting(self):
        return self._count

    def wait(self, timeout=None):
        """Block until ``parties`` threads have called wait.  Answers this
        thread's arrival index (0 .. parties-1), as CPython does, so exactly
        one waiter can be singled out to do follow-up work."""
        self._mutex.acquire()
        index = self._count
        self._count += 1
        if self._count >= self.parties:
            # Last to arrive: release the whole cohort and reopen the barrier.
            self._count = 0
            waiters = self._waiters
            self._waiters = []
            self._mutex.release()
            if self._action is not None:
                self._action()
            for w in waiters:
                w.release()
            return index
        own = _new_lock()
        own.acquire()               # pre-acquired, so the next acquire parks
        self._waiters.append(own)
        self._mutex.release()
        own.acquire()               # parks here until the last party arrives
        if self.broken:
            raise BrokenBarrierError()
        return index

    def reset(self):
        """Return the barrier to the empty state.  Any thread still parked is
        released with BrokenBarrierError, matching CPython -- a reset while
        someone waits is a programming error, not a quiet no-op."""
        self._mutex.acquire()
        waiters = self._waiters
        self._waiters = []
        self._count = 0
        if waiters:
            self.broken = True
        self._mutex.release()
        for w in waiters:
            w.release()

    def abort(self):
        """Put the barrier into the broken state and release every waiter."""
        self._mutex.acquire()
        self.broken = True
        waiters = self._waiters
        self._waiters = []
        self._count = 0
        self._mutex.release()
        for w in waiters:
            w.release()
