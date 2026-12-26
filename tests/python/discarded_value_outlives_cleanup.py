"""A value Python discards as the last statement of a ``with`` or ``try``
body is gone by the time the cleanup runs.

Grail runs a ``with`` body and a ``try`` body as blocks, and a block's value
is its last statement's.  The ``ensure:`` that runs ``__exit__`` -- or the
``finally`` -- held that value until the cleanup returned, so a value Python
had already thrown away stayed reachable through it.  An unawaited coroutine
then survived a ``gc.collect()`` made in the cleanup, and the "was never
awaited" RuntimeWarning did not come until later.  unittest.mock's
``assertNeverAwaited`` is that shape: a ``@contextmanager`` that collects
after its ``yield`` and asserts the warning (test_unittest.testmock.testasync).

The ``with`` half was the IR arm's: the text arm already ends the body with
``true``.  The ``try``/``finally`` half was both arms', through
BaseException >> ___ensureFinally___:finally:.

CPython frees a discarded value at once, so each cleanup sees it collected;
the gc.collect() calls are what Grail needs and change nothing there.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import gc
import sys
import warnings
import weakref
from contextlib import contextmanager


async def never_awaited():
    pass


SEEN = []


def _never_awaited_count(w):
    return sum(1 for x in w
               if issubclass(x.category, RuntimeWarning)
               and 'never awaited' in str(x.message))


def _cleanup(w):
    """What a cleanup does: collect, then note what it saw."""
    gc.collect()
    SEEN.append(_never_awaited_count(w))


def _observe(body):
    """The warning count each cleanup saw, then the count once all is done."""
    gc.collect()
    del SEEN[:]
    with warnings.catch_warnings(record=True) as w:
        warnings.simplefilter('always')
        body(w)
        gc.collect()
        total = _never_awaited_count(w)
    return SEEN + [total]


@contextmanager
def collecting(w):
    yield
    _cleanup(w)


class Collecting:
    def __init__(self, w):
        self.w = w

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        _cleanup(self.w)
        return False


class AsyncCollecting:
    def __init__(self, w):
        self.w = w

    async def __aenter__(self):
        return self

    async def __aexit__(self, *exc):
        _cleanup(self.w)
        return False


class Noop:
    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False


def _run(coro):
    try:
        coro.send(None)
    except StopIteration as e:
        return e.value
    raise AssertionError('the coroutine suspended')


# ---------------------------------------------------------------- bodies

def body_contextmanager(w):
    with collecting(w):
        never_awaited()


def body_class_manager(w):
    with Collecting(w):
        never_awaited()


def body_two_items(w):
    with Collecting(w), Noop():
        never_awaited()


def body_ends_in_if(w, flag=True):
    with Collecting(w):
        if flag:
            never_awaited()


def body_try_finally(w):
    try:
        never_awaited()
    finally:
        _cleanup(w)


def body_try_except_finally(w):
    try:
        never_awaited()
    except KeyError:
        pass
    finally:
        _cleanup(w)


def body_try_else_finally(w):
    try:
        pass
    except KeyError:
        pass
    else:
        never_awaited()
    finally:
        _cleanup(w)


async def _async_body(w):
    async with AsyncCollecting(w):
        never_awaited()


def body_async_with(w):
    _run(_async_body(w))


class Thing:
    pass


REFS = []


def make_thing():
    t = Thing()
    REFS.append(weakref.ref(t))
    return t


class SeesThingGone:
    def __enter__(self):
        return self

    def __exit__(self, *exc):
        gc.collect()
        SEEN.append(REFS[-1]() is None)
        return False


def body_plain_object():
    with SeesThingGone():
        make_thing()


def body_plain_object_try_finally():
    try:
        make_thing()
    finally:
        gc.collect()
        SEEN.append(REFS[-1]() is None)


def with_return():
    with Noop():
        return 5


def two_items_return():
    with Noop(), Noop():
        return 6


def try_finally_return():
    try:
        return 7
    finally:
        pass


def with_break():
    for i in range(3):
        with Noop():
            if i == 1:
                break
    return i


def try_finally_continue():
    seen = []
    for i in range(3):
        try:
            if i == 1:
                continue
            seen.append(i)
        finally:
            seen.append('f')
    return seen


def with_assigns_through():
    with Noop() as cm:
        x = cm
    return x is not None


# ---------------------------------------------------------------- checks

def check_with_contextmanager():
    return _observe(body_contextmanager)


def check_with_class_manager():
    return _observe(body_class_manager)


def check_with_two_items():
    return _observe(body_two_items)


def check_with_body_ends_in_if():
    return _observe(body_ends_in_if)


def check_try_finally():
    return _observe(body_try_finally)


def check_try_except_finally():
    return _observe(body_try_except_finally)


def check_try_else_finally():
    return _observe(body_try_else_finally)


def check_async_with():
    return _observe(body_async_with)


def check_plain_object_gone_in_exit():
    gc.collect()
    del SEEN[:]
    body_plain_object()
    body_plain_object_try_finally()
    return list(SEEN)


def check_control_flow_still_flows():
    return [with_return(), two_items_return(), try_finally_return(),
            with_break(), try_finally_continue(), with_assigns_through()]


def _results():
    checks = {
        'with_contextmanager': check_with_contextmanager,
        'with_class_manager': check_with_class_manager,
        'with_two_items': check_with_two_items,
        'with_body_ends_in_if': check_with_body_ends_in_if,
        'try_finally': check_try_finally,
        'try_except_finally': check_try_except_finally,
        'try_else_finally': check_try_else_finally,
        'async_with': check_async_with,
        'plain_object_gone_in_exit': check_plain_object_gone_in_exit,
        'control_flow_still_flows': check_control_flow_still_flows,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'with_contextmanager': [1, 1],
    'with_class_manager': [1, 1],
    'with_two_items': [1, 1],
    'with_body_ends_in_if': [1, 1],
    'try_finally': [1, 1],
    'try_except_finally': [1, 1],
    'try_else_finally': [1, 1],
    'async_with': [1, 1],
    'plain_object_gone_in_exit': [True, True],
    'control_flow_still_flows': [5, 6, 7, 1, [0, 'f', 'f', 2, 'f'], True],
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
