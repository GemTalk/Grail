"""_thread's lock and RLock take acquire's blocking and timeout by name.

CPython's ``acquire(blocking=True, timeout=-1)`` takes either argument by
position or by name, takes ``blocking`` by its truth, and checks both
(Modules/_threadmodule.c, lock_acquire_parse_args).  Grail's lock dropped
any keyword, so ``acquire(blocking=False)`` on a held lock waited for it --
with no other thread to release it, the scheduler stopped the program -- and
``acquire(timeout=0.05)`` waited until the lock was free.  Its RLock ignored
a timeout by position too, and ``acquire(0)`` on a lock was not a Boolean
to Smalltalk.

Each attempt on a held lock is made while another thread holds it, and that
thread lets it go when the attempt returns or after two seconds, so an
attempt that waits shows up as True instead of hanging the run.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
import threading
import time

import _thread


KINDS = (('lock', _thread.allocate_lock), ('rlock', _thread.RLock))


def _outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def _attempt_on_held(make, *args, **kwargs):
    """lock.acquire(*args, **kwargs) while another thread holds the lock."""
    lock = make()
    ready, done = threading.Event(), threading.Event()

    def hold():
        lock.acquire()
        ready.set()
        done.wait(2)
        lock.release()

    holder = threading.Thread(target=hold)
    holder.start()
    ready.wait()
    result = _outcome(lambda: lock.acquire(*args, **kwargs))
    done.set()
    if result is True:
        lock.release()
    holder.join()
    return result


def _per_kind(f):
    return {name: f(make) for name, make in KINDS}


def check_held_nonblocking():
    return _per_kind(lambda make: [
        _attempt_on_held(make, blocking=False),
        _attempt_on_held(make, False),
        _attempt_on_held(make, 0),
        _attempt_on_held(make, blocking=0),
        _attempt_on_held(make, []),
    ])


def check_held_timeout():
    return _per_kind(lambda make: [
        _attempt_on_held(make, timeout=0.05),
        _attempt_on_held(make, True, 0.05),
        _attempt_on_held(make, blocking=True, timeout=0.05),
        _attempt_on_held(make, timeout=0),
    ])


def check_waits_then_takes():
    def run(make):
        lock = make()
        ready = threading.Event()

        def hold():
            lock.acquire()
            ready.set()
            time.sleep(0.05)
            lock.release()

        holder = threading.Thread(target=hold)
        holder.start()
        ready.wait()
        got = lock.acquire(timeout=5)
        if got:
            lock.release()
        holder.join()
        return got
    return _per_kind(run)


def check_free_lock():
    def run(make):
        out = []
        for args, kwargs in (((), {'timeout': 1}), ((), {'timeout': True}),
                             ((False, -1), {}), ((), {'blocking': [], 'timeout': -1}),
                             ((), {'blocking': False, 'timeout': -1.0})):
            lock = make()
            got = _outcome(lambda: lock.acquire(*args, **kwargs))
            out.append(got)
            if got is True:
                lock.release()
        return out
    return _per_kind(run)


def check_argument_errors():
    cases = (((1, 2, 3), {}), ((), {'x': 1}), ((True,), {'blocking': True}),
             ((True, 1), {'timeout': 1}), ((), {'timeout': 'a'}),
             ((), {'timeout': float('nan')}), ((), {'timeout': 10 ** 10}),
             ((), {'timeout': 1e10}), ((), {'timeout': float('inf')}),
             ((), {'timeout': -0.5}), ((False, 1), {}),
             ((), {'blocking': False, 'timeout': 0}))

    def run(make):
        out = []
        for args, kwargs in cases:
            lock = make()
            got = _outcome(lambda: lock.acquire(*args, **kwargs))
            out.append(got)
            if got is True:
                lock.release()
        return out
    return _per_kind(run)


def check_rlock_owner_reenters():
    lock = _thread.RLock()
    out = [lock.acquire(), lock.acquire(blocking=False), lock.acquire(timeout=0),
           lock.acquire(False)]
    for i in range(4):
        lock.release()
    out.append(lock.locked())
    return out


def check_threading_rlock():
    lock = threading.RLock()
    held = _attempt_on_held(threading.RLock, False)
    timed = _attempt_on_held(threading.RLock, timeout=0.05)
    out = [held, timed, lock.acquire(0), lock.acquire(blocking=False)]
    lock.release()
    lock.release()
    return out


def _results():
    checks = {
        'held_nonblocking': check_held_nonblocking,
        'held_timeout': check_held_timeout,
        'waits_then_takes': check_waits_then_takes,
        'free_lock': check_free_lock,
        'argument_errors': check_argument_errors,
        'rlock_owner_reenters': check_rlock_owner_reenters,
        'threading_rlock': check_threading_rlock,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'held_nonblocking': {'lock': [False, False, False, False, False], 'rlock': [False, False, False, False, False]},
    'held_timeout': {'lock': [False, False, False, False], 'rlock': [False, False, False, False]},
    'waits_then_takes': {'lock': True, 'rlock': True},
    'free_lock': {'lock': [True, True, True, True, True], 'rlock': [True, True, True, True, True]},
    'argument_errors': {'lock': ['TypeError: acquire() takes at most 2 arguments (3 given)', "TypeError: acquire() got an unexpected keyword argument 'x'", "TypeError: argument for acquire() given by name ('blocking') and position (1)", 'TypeError: acquire() takes at most 2 arguments (3 given)', "TypeError: 'str' object cannot be interpreted as an integer or float", 'ValueError: Invalid value NaN (not a number)', 'OverflowError: timestamp out of range for C PyTime_t', 'OverflowError: timestamp out of range for C PyTime_t', 'OverflowError: timestamp out of range for C PyTime_t', 'ValueError: timeout value must be a non-negative number', "ValueError: can't specify a timeout for a non-blocking call", "ValueError: can't specify a timeout for a non-blocking call"], 'rlock': ['TypeError: acquire() takes at most 2 arguments (3 given)', "TypeError: acquire() got an unexpected keyword argument 'x'", "TypeError: argument for acquire() given by name ('blocking') and position (1)", 'TypeError: acquire() takes at most 2 arguments (3 given)', "TypeError: 'str' object cannot be interpreted as an integer or float", 'ValueError: Invalid value NaN (not a number)', 'OverflowError: timestamp out of range for C PyTime_t', 'OverflowError: timestamp out of range for C PyTime_t', 'OverflowError: timestamp out of range for C PyTime_t', 'ValueError: timeout value must be a non-negative number', "ValueError: can't specify a timeout for a non-blocking call", "ValueError: can't specify a timeout for a non-blocking call"]},
    'rlock_owner_reenters': [True, True, True, True, False],
    'threading_rlock': [False, False, True, True],
}

_OUT = _results()

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _OUT.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _OUT.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
