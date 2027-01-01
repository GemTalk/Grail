# GRAIL: trimmed test.support.threading_helper.
#
# Grail's threading is cooperative green threads on native _thread (never
# truly parallel).  The decorators here are passthroughs (Grail drops
# method decorators anyway); the helpers are best-effort.

import _thread
import contextlib
import threading
import time
import unittest

from test import support


def _passthrough(func):
    return func


# Upstream probes for the WebAssembly platforms that have no threads.
can_start_thread = True


# ``reap_threads`` is used BARE (``@threading_helper.reap_threads``), so it is
# the decorator itself.
reap_threads = _passthrough


def requires_working_threading(*, module=False):
    """Upstream is CALLED -- ``@requires_working_threading()`` -- and returns a
    decorator, or raises SkipTest when asked to skip a whole module.

    Aliasing it to _passthrough gave it _passthrough's signature, so the call
    with no arguments raised TypeError.  That went unnoticed because a
    class-body decorator that raises is silently dropped, leaving the method
    undecorated -- which for a passthrough looks identical to success, right
    up until the swallow is removed.

    Grail's threads are cooperative green threads, so they always "work" for
    the purpose these tests ask about.
    """
    if module:
        return None
    return _passthrough


# Upstream's, verbatim from 3.14.8: Grail's threading reports a thread's
# uncaught exception through threading.excepthook, as CPython's does.
class catch_threading_exception:
    """
    Context manager catching threading.Thread exception using
    threading.excepthook.

    Attributes set when an exception is caught:

    * exc_type
    * exc_value
    * exc_traceback
    * thread

    See threading.excepthook() documentation for these attributes.

    These attributes are deleted at the context manager exit.

    Usage:

        with threading_helper.catch_threading_exception() as cm:
            # code spawning a thread which raises an exception
            ...

            # check the thread exception, use cm attributes:
            # exc_type, exc_value, exc_traceback, thread
            ...

        # exc_type, exc_value, exc_traceback, thread attributes of cm no longer
        # exists at this point
        # (to avoid reference cycles)
    """

    def __init__(self):
        self.exc_type = None
        self.exc_value = None
        self.exc_traceback = None
        self.thread = None
        self._old_hook = None

    def _hook(self, args):
        self.exc_type = args.exc_type
        self.exc_value = args.exc_value
        self.exc_traceback = args.exc_traceback
        self.thread = args.thread

    def __enter__(self):
        self._old_hook = threading.excepthook
        threading.excepthook = self._hook
        return self

    def __exit__(self, *exc_info):
        threading.excepthook = self._old_hook
        del self.exc_type
        del self.exc_value
        del self.exc_traceback
        del self.thread


def start_threads(threads, unlock=None):
    """Return a context manager that starts `threads` on entry and joins
    them on exit.  Cooperative in Grail, but the API shape holds."""
    return _StartThreads(threads, unlock)


class _StartThreads:
    def __init__(self, threads, unlock):
        self.threads = list(threads)
        self.unlock = unlock
        self.started = []

    def __enter__(self):
        for t in self.threads:
            t.start()
            self.started.append(t)
        return self

    def __exit__(self, *exc):
        if self.unlock is not None:
            self.unlock()
        for t in self.started:
            t.join()
        return False


@contextlib.contextmanager
def wait_threads_exit(timeout=None):
    """
    bpo-31234: Context manager to wait until all threads created in the with
    statement exit.

    Use _thread.count() to check if threads exited. Indirectly, wait until
    threads exit the internal t_bootstrap() C function of the _thread module.

    threading_setup() and threading_cleanup() are designed to emit a warning
    if a test leaves running threads in the background. This context manager
    is designed to cleanup threads started by the _thread.start_new_thread()
    which doesn't allow to wait for thread exit, whereas thread.Thread has a
    join() method.
    """
    if timeout is None:
        timeout = support.SHORT_TIMEOUT
    old_count = _thread._count()
    try:
        yield
    finally:
        start_time = time.monotonic()
        for _ in support.sleeping_retry(timeout, error=False):
            support.gc_collect()
            count = _thread._count()
            if count <= old_count:
                break
        else:
            dt = time.monotonic() - start_time
            msg = (f"wait_threads() failed to cleanup {count - old_count} "
                   f"threads after {dt:.1f} seconds "
                   f"(count: {count}, old count: {old_count})")
            raise AssertionError(msg)


def join_thread(thread, timeout=None):
    thread.join(timeout)


def threading_setup():
    return (threading.active_count(),)


def threading_cleanup(*original_values):
    return None


def run_concurrently(worker_func, nthreads=None, args=(), kwargs={}):
    """Run the worker function(s) concurrently in multiple threads.

    If `worker_func` is a single callable, it is used for all threads.
    If it is a list of callables, each callable is used for one thread.

    GRAIL: upstream re-raises through catch_threading_exception.  Here each
    worker records its own exception and the first is re-raised after the
    join, which needs no hook.  Grail's Thread takes no ``kwargs=``, so the
    wrapper closes over args/kwargs instead.
    """
    from collections.abc import Iterable

    if nthreads is None:
        nthreads = len(worker_func)
    if not isinstance(worker_func, Iterable):
        worker_func = [worker_func] * nthreads
    assert len(worker_func) == nthreads

    barrier = threading.Barrier(nthreads)
    errors = []

    def wrapper_func(func):
        # Wait for all threads to reach this point before proceeding.
        barrier.wait()
        try:
            func(*args, **kwargs)
        except BaseException as exc:
            errors.append(exc)

    workers = [threading.Thread(target=wrapper_func, args=(func,))
               for func in worker_func]
    with start_threads(workers):
        pass
    if errors:
        raise errors[0]
