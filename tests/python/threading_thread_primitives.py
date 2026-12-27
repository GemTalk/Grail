"""`threading` hands out `_thread`'s own primitives, as CPython's does.

CPython's threading binds them once, at module level
(`get_ident = _thread.get_ident`), so `threading.get_ident` IS
`_thread.get_ident`.  Grail's wrapped each one in a module-level function that
ran `import _thread` on every call.  An import inside a function costs about
7 us in Grail, so `threading.get_ident()` cost 8 us against 0.9 for
`_thread.get_ident()`, and a `threading.RLock` acquire and release, which ask
for the caller's ident twice, cost 51 us (#3378).  The wrappers were there
because, inside a class method, the name `_thread` once resolved to Grail's
`_thread` class rather than the module.

Grail now binds them the same way.  Once threading is deployed, a later
session's `threading.get_ident` is an equal copy of `_thread.get_ident`
rather than the same object (#3033), so the rows compare with `==`.  They
check that the binding is _thread's function, and that what is built on these
primitives still behaves: idents inside threads, RLock ownership and re-entry,
and Condition.

Every expectation was measured against CPython 3.14.
"""

import inspect
import threading
import _thread

RESULTS = {}


def check(name, got, want):
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:120])


# ------------------------------------------------ the primitives are _thread's

# == rather than `is`: once threading is deployed, a later session's binding
# is an equal copy of _thread's function, not the same object (#3033).
check("threading.get_ident is _thread's get_ident",
      threading.get_ident == _thread.get_ident, True)

check('threading.get_ident is a built-in function',
      repr(threading.get_ident), '<built-in function get_ident>')

check('threading.get_ident() answers the same ident as _thread.get_ident()',
      threading.get_ident() == _thread.get_ident(), True)

check('threading.get_ident has the signature ()',
      str(inspect.signature(threading.get_ident)), '()')

check("the main thread's ident is _thread._get_main_thread_ident()",
      threading.main_thread().ident == _thread._get_main_thread_ident(), True)

check('threading.Lock() is the lock _thread.allocate_lock() makes',
      type(threading.Lock()) is type(_thread.allocate_lock()), True)


# ------------------------------------------- idents inside a started thread

_seen = {}


def _record():
    _seen['ident'] = threading.get_ident()
    _seen['current'] = threading.current_thread().ident


_worker = threading.Thread(target=_record)
_worker.start()
_worker.join()

check("inside a thread, get_ident() is that thread's ident",
      _seen.get('ident') == _worker.ident, True)

check("inside a thread, get_ident() is current_thread()'s ident",
      _seen.get('ident') == _seen.get('current'), True)

check("a started thread's ident is not the main thread's",
      _seen.get('ident') != threading.main_thread().ident, True)


# ------------------------------------------- an RLock still knows its owner

def _rlock_reentry():
    r = threading.RLock()
    r.acquire()
    r.acquire()
    held_twice = r._is_owned()
    r.release()
    still_held = r._is_owned()
    r.release()
    return (held_twice, still_held, r._is_owned())


check('an RLock taken twice is held until released twice',
      _rlock_reentry(), (True, True, False))


def _rlock_foreign_release():
    r = threading.RLock()
    r.acquire()
    out = {}

    def other():
        try:
            r.release()
            out['got'] = 'released'
        except RuntimeError:
            out['got'] = 'RuntimeError'
    t = threading.Thread(target=other)
    t.start()
    t.join()
    r.release()
    return out.get('got')


check('releasing an RLock another thread holds raises RuntimeError',
      _rlock_foreign_release(), 'RuntimeError')


def _rlock_excludes():
    r = threading.RLock()
    r.acquire()
    out = {}

    def other():
        out['got'] = r.acquire(blocking=False)
    t = threading.Thread(target=other)
    t.start()
    t.join()
    r.release()
    return out.get('got')


check('another thread cannot take an RLock that is held',
      _rlock_excludes(), False)


# ------------------------------------------ Condition, built on the RLock

def _condition_round_trip():
    c = threading.Condition()
    box = []

    def producer():
        with c:
            box.append(threading.get_ident())
            c.notify()
    with c:
        t = threading.Thread(target=producer)
        t.start()
        woke = c.wait_for(lambda: box, timeout=10)
    t.join()
    return (bool(woke), box[0] == t.ident)


check('a Condition wait is woken by a notify from another thread',
      _condition_round_trip(), (True, True))


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    for _name in sorted(RESULTS):
        _v = RESULTS[_name]
        print('%-4s %s' % ('OK' if _v is True else 'FAIL', _name),
              '' if _v is True else _v)
