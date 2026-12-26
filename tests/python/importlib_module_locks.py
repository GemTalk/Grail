"""importlib._bootstrap's per-module import locks, and _thread.TIMEOUT_MAX.

CPython's _bootstrap has _ModuleLock, a re-entrant lock that raises
_DeadlockError rather than wait for a lock whose owner waits for one of its
own, and _get_module_lock, which keeps one per module name in _module_locks
until it is collected.  Grail's _bootstrap had none of them, and _thread had
no TIMEOUT_MAX, so test_importlib's test_locks failed to import: 32 tests,
reported as one error.

Grail's import takes none of these locks; they are here for the code that
takes them by name.  The checks stay to what CPython shows: the two tables
are session-local in Grail, and its _ModuleLockManager takes no lock.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import gc
import sys
import threading
import time
import weakref

import _thread
from importlib import _bootstrap


def _collect():
    for i in range(3):
        gc.collect()


def _raised(f):
    try:
        f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)
    return 'no error'


def check_timeout_max():
    return [_thread.TIMEOUT_MAX, type(_thread.TIMEOUT_MAX).__name__]


def check_names():
    names = ('_List', '_module_locks', '_blocking_on', '_BlockingOnManager',
             '_DeadlockError', '_has_deadlocked', '_ModuleLock',
             '_DummyModuleLock', '_get_module_lock', '_lock_unlock_module')
    return [[n for n in names if not hasattr(_bootstrap, n)],
            issubclass(_bootstrap._DeadlockError, RuntimeError)]


def check_reentrant():
    lock = _bootstrap._ModuleLock('grail_mlk_a')
    out = [lock.locked(), lock.acquire(), lock.acquire(), lock.locked(),
           lock.release(), lock.locked(), lock.release(), lock.locked()]
    out.append(repr(lock).startswith("_ModuleLock('grail_mlk_a') at "))
    return out


def check_release_unowned():
    lock = _bootstrap._ModuleLock('grail_mlk_b')
    out = [_raised(lock.release)]
    lock.acquire()
    other = []
    t = threading.Thread(target=lambda: other.append(_raised(lock.release)))
    t.start()
    t.join()
    out.append(other)
    out.append(lock.locked())
    lock.release()
    return out


def check_waits_for_owner():
    lock = _bootstrap._ModuleLock('grail_mlk_c')
    order = []
    lock.acquire()

    def other():
        lock.acquire()
        order.append('other has it')
        lock.release()

    t = threading.Thread(target=other)
    t.start()
    time.sleep(0.05)
    order.append('owner releases')
    lock.release()
    t.join()
    return [order, lock.locked()]


def check_deadlock_detected():
    a = _bootstrap._ModuleLock('grail_mlk_d1')
    b = _bootstrap._ModuleLock('grail_mlk_d2')
    barrier = threading.Barrier(2)
    results = []

    def take(first, second):
        first.acquire()
        barrier.wait()
        try:
            second.acquire()
        except _bootstrap._DeadlockError:
            got = False
        else:
            got = True
        results.append(got)
        if got:
            second.release()
        first.release()

    threads = [threading.Thread(target=take, args=(a, b)),
               threading.Thread(target=take, args=(b, a))]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    return [len(results), results.count(False) >= 1, a.locked(), b.locked()]


def check_has_deadlocked():
    class Lock:
        def __init__(self, owner):
            self.owner = owner

    def ask(target, candidates, graph):
        return _bootstrap._has_deadlocked(
            target, seen_ids=set(), candidate_ids=candidates,
            blocking_on=graph)

    return [ask(1, [1], {}),
            ask(1, [2], {2: [Lock(1)]}),
            ask(1, [2], {2: [Lock(3)], 3: [Lock(1)]}),
            ask(1, [2], {}),
            ask(1, [2], {2: [Lock(3)], 3: [Lock(2)]})]


def check_lifetime():
    name = 'grail_mlk_e'
    before = name in _bootstrap._module_locks
    lock = _bootstrap._get_module_lock(name)
    same = _bootstrap._get_module_lock(name) is lock
    held = name in _bootstrap._module_locks
    kind = type(lock).__name__
    wr = weakref.ref(lock)
    del lock
    _collect()
    return [before, same, held, kind, name in _bootstrap._module_locks,
            wr() is None]


def check_lock_unlock_module():
    name = 'grail_mlk_f'
    out = [_bootstrap._lock_unlock_module(name)]
    _collect()
    out.append(name in _bootstrap._module_locks)
    return out


def check_dummy_lock():
    lock = _bootstrap._DummyModuleLock('grail_mlk_g')
    return [lock.acquire(), lock.acquire(), lock.release(), lock.release(),
            _raised(lock.release),
            repr(lock).startswith("_DummyModuleLock('grail_mlk_g') at ")]


def _results():
    checks = {
        'timeout_max': check_timeout_max,
        'names': check_names,
        'reentrant': check_reentrant,
        'release_unowned': check_release_unowned,
        'waits_for_owner': check_waits_for_owner,
        'deadlock_detected': check_deadlock_detected,
        'has_deadlocked': check_has_deadlocked,
        'lifetime': check_lifetime,
        'lock_unlock_module': check_lock_unlock_module,
        'dummy_lock': check_dummy_lock,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'timeout_max': [9223372036.0, 'float'],
    'names': [[], True],
    'reentrant': [False, True, True, True, None, True, None, False, True],
    'release_unowned': ['RuntimeError: cannot release un-acquired lock', ['RuntimeError: cannot release un-acquired lock'], True],
    'waits_for_owner': [['owner releases', 'other has it'], False],
    'deadlock_detected': [2, True, False, False],
    'has_deadlocked': [True, True, True, False, False],
    'lifetime': [False, True, True, '_ModuleLock', False, True],
    'lock_unlock_module': [None, False],
    'dummy_lock': [True, True, None, None, 'RuntimeError: cannot release un-acquired lock', True],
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
