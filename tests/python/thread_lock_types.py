"""threading's Lock and RLock are _thread's, as in CPython 3.13 and later.

CPython's threading binds `Lock = _thread.LockType`, and `threading.RLock()`
answers `_thread.RLock`, whose private methods `_is_owned`, `_release_save`,
`_acquire_restore` and `_recursion_count` Condition uses.  Grail's
`threading.Lock` was a function, so `isinstance(x, threading.Lock)` raised
TypeError; `_thread.LockType` did not exist; and `threading.RLock` was the
pure-Python class, 22 us per acquire and release against 2 for _thread's,
because _thread's had none of those methods (#3390).

The rows check the names and reprs CPython gives the two types, the private
methods' answers, Condition over the default RLock, and that the owner of an
RLock is the calling thread even when it was taken in a generator body.

Every expectation was measured against CPython 3.14.
"""

import functools
import threading
import warnings

import _thread

RESULTS = {}


def check(name, got, want):
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:120])


def raises(fn):
    try:
        fn()
    except Exception as e:
        return (type(e).__name__, str(e))
    return None


def in_thread(fn):
    out = []
    t = threading.Thread(target=lambda: out.append(fn()))
    t.start()
    t.join()
    return out[0]


# ------------------------------------------------------------------ the lock

check('_thread.LockType is the type of allocate_lock()',
      _thread.LockType is type(_thread.allocate_lock()), True)

check('_thread.lock is _thread.LockType',
      _thread.lock is _thread.LockType, True)

check('threading.Lock is _thread.LockType',
      threading.Lock is _thread.LockType, True)

check('threading.Lock() is a threading.Lock',
      isinstance(threading.Lock(), threading.Lock), True)

check("the lock type is _thread's lock",
      (_thread.LockType.__module__, _thread.LockType.__name__,
       _thread.LockType.__qualname__, repr(_thread.LockType)),
      ('_thread', 'lock', 'lock', "<class '_thread.lock'>"))


def _lock_reprs():
    lock = threading.Lock()
    before = repr(lock)
    lock.acquire()
    during = repr(lock)
    lock.release()
    tail = ' object at %s>' % hex(id(lock))
    return (before == '<unlocked _thread.lock' + tail,
            during == '<locked _thread.lock' + tail)


check('a lock prints locked or unlocked, its type and its address',
      _lock_reprs(), (True, True))

check('the lock type takes no arguments',
      (raises(lambda: _thread.LockType(1)),
       raises(lambda: _thread.LockType(*(1, 2))),
       raises(lambda: _thread.LockType(x=1)),
       raises(lambda: _thread.LockType(1, x=1))),
      (('TypeError', 'lock expected 0 arguments, got 1'),
       ('TypeError', 'lock expected 0 arguments, got 2'),
       ('TypeError', 'lock() takes no keyword arguments'),
       ('TypeError', 'lock() takes no keyword arguments')))


# ----------------------------------------------------------------- the RLock

check('threading.RLock() is a _thread.RLock',
      type(threading.RLock()) is _thread.RLock, True)

check("the RLock type is _thread's RLock",
      (_thread.RLock.__module__, _thread.RLock.__qualname__,
       repr(_thread.RLock)),
      ('_thread', 'RLock', "<class '_thread.RLock'>"))


check('the RLock type ignores its arguments, as CPython 3.14 does',
      [type(r) is _thread.RLock
       for r in (_thread.RLock(1), _thread.RLock(*(1, 2)),
                 _thread.RLock(x=1), _thread.RLock(1, x=1))],
      [True, True, True, True])


def _rlock_reprs():
    r = threading.RLock()
    tail = ' at %s>' % hex(id(r))
    before = repr(r) == '<unlocked _thread.RLock object owner=0 count=0' + tail
    r.acquire()
    r.acquire()
    during = repr(r) == ('<locked _thread.RLock object owner=%d count=2'
                         % threading.get_ident()) + tail
    r.release()
    r.release()
    return before, during


check('an RLock prints its state, its owner, its count and its address',
      _rlock_reprs(), (True, True))


def _owned_and_counts():
    r = threading.RLock()
    out = [r._is_owned(), r._recursion_count()]
    r.acquire()
    out += [r._is_owned(), r._recursion_count()]
    r.acquire()
    out += [r._recursion_count(),
            in_thread(lambda: (r._is_owned(), r._recursion_count()))]
    r.release()
    r.release()
    out += [r._is_owned(), r._recursion_count()]
    return out


check('_is_owned and _recursion_count answer for the calling thread',
      _owned_and_counts(), [False, 0, True, 1, 2, (False, 0), False, 0])

def _foreign_release():
    r = threading.RLock()
    r.acquire()
    other = in_thread(lambda: raises(r.release))
    still = r._is_owned()
    r.release()
    return other, still


check('releasing an RLock another thread holds raises, and keeps it held',
      _foreign_release(),
      (('RuntimeError', 'cannot release un-acquired lock'), True))

check('_release_save on an unheld RLock raises',
      raises(lambda: threading.RLock()._release_save()),
      ('RuntimeError', 'cannot release un-acquired lock'))


def _save_and_restore():
    r = threading.RLock()
    r.acquire()
    r.acquire()
    state = r._release_save()
    free = in_thread(lambda: r.acquire(False) and (r.release() or True))
    r._acquire_restore(state)
    restored = (r._recursion_count(), r._is_owned())
    r.release()
    r.release()
    return (state == (2, threading.get_ident()), free, restored,
            r._is_owned())


check('_release_save frees every level and _acquire_restore puts them back',
      _save_and_restore(), (True, True, (2, True), False))


def _arguments_are_deprecated():
    with warnings.catch_warnings(record=True) as w:
        warnings.simplefilter('always')
        r = threading.RLock(1)
    return (type(r) is _thread.RLock,
            [(c.category.__name__, str(c.message)) for c in w])


check('arguments to RLock() are deprecated, as in 3.14',
      _arguments_are_deprecated(),
      (True, [('DeprecationWarning',
               'Passing arguments to RLock is deprecated and will be '
               'removed in 3.15')]))


def _generator_hold():
    def body(r):
        r.acquire()
        yield r._recursion_count()

    r = threading.RLock()
    g = body(r)
    inside = next(g)
    outside = (r._is_owned(), r._recursion_count())
    r.release()
    return inside, outside, r._is_owned()


check('an RLock taken in a generator is held by the thread running it',
      _generator_hold(), (1, (True, 1), False))


def _python_rlock():
    r = threading._PyRLock()
    r.acquire()
    r.acquire()
    state = r._release_save()
    r._acquire_restore(state)
    r.release()
    r.release()
    return (threading._PyRLock is threading._RLock, type(r) is threading._RLock,
            isinstance(r, _thread.RLock), r._is_owned(), state[0])


# Not its __name__: Grail's class is still named RLock (threading.py says why).
check('threading._PyRLock is still the pure-Python RLock',
      _python_rlock(), (True, True, False, False, 2))

check('threading.RLock is a function named RLock',
      (type(threading.RLock).__name__, threading.RLock.__name__,
       threading.RLock.__qualname__, isinstance(threading.RLock, type)),
      ('function', 'RLock', 'RLock', False))


# ------------------------------------------------------------- what uses it

check("Condition's default lock is a _thread.RLock",
      type(threading.Condition()._lock) is _thread.RLock, True)


def _condition_waits_holding_twice():
    c = threading.Condition()
    box = []

    def notifier():
        with c:
            box.append(1)
            c.notify()

    with c:
        with c:
            t = threading.Thread(target=notifier)
            t.start()
            woke = c.wait_for(lambda: box, timeout=10)
            count = c._lock._recursion_count()
    t.join()
    return bool(woke), count


check('a Condition wait holding its RLock twice lets a notifier in',
      _condition_waits_holding_twice(), (True, 2))


@functools.lru_cache(maxsize=4)
def _square(n):
    return n * n


check('lru_cache, which guards itself with _thread.RLock, still caches',
      ([_square(3), _square(3)], _square.cache_info().hits), ([9, 9], 1))


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    for _name in sorted(RESULTS):
        _v = RESULTS[_name]
        print('%-4s %s' % ('OK' if _v is True else 'FAIL', _name),
              '' if _v is True else _v)
