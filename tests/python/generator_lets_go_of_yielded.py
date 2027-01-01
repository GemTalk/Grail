"""A suspended generator does not keep the value it last yielded.

CPython moves the value out of the generator's frame when it yields, so once
the consumer drops it the object is gone while the generator still waits.
concurrent.futures relies on that: as_completed() and map() yield futures and
results the caller may drop one by one (test_free_reference_yielded_future).

Each row drops the yielded object, collects, and asks a weak reference.
"""

import gc
import sys
import weakref


class Obj:
    pass


def _gone(ref):
    gc.collect()
    return ref() is None


def _each(iterator):
    out = []
    for x in iterator:
        ref = weakref.ref(x)
        del x
        out.append(_gone(ref))
    return out


def _pops(n):
    items = [Obj() for _ in range(n)]
    while items:
        yield items.pop()


def _two_yields():
    yield Obj()
    yield Obj()


def _delegates():
    yield from _pops(3)


def _delegates_twice():
    yield from _delegates()


def _delegates_to_map():
    yield from map(lambda i: Obj(), range(3))


def _echo():
    got = []
    while len(got) < 2:
        got.append((yield Obj()))
    return got


def _catches():
    try:
        yield Obj()
    except ValueError:
        yield Obj()


async def _agen():
    for _ in range(3):
        yield Obj()


def _drive(coro):
    try:
        coro.send(None)
    except StopIteration as e:
        return e.value
    raise AssertionError('the coroutine suspended')


def by_next():
    g = _pops(3)
    x = next(g)
    ref = weakref.ref(x)
    del x
    gone = _gone(ref)
    return gone, len(list(g))


def by_send():
    g = _echo()
    x = next(g)
    ref = weakref.ref(x)
    del x
    first = _gone(ref)
    x = g.send('a')
    ref = weakref.ref(x)
    del x
    second = _gone(ref)
    try:
        g.send('b')
    except StopIteration as e:
        return first, second, e.value


def by_throw():
    g = _catches()
    next(g)
    x = g.throw(ValueError('v'))
    ref = weakref.ref(x)
    del x
    return _gone(ref), list(g)


def sent_value():
    """The object sent in is the body's to keep or drop."""
    def body():
        x = yield
        ref = weakref.ref(x)
        del x
        yield ref
    g = body()
    next(g)
    ref = g.send(Obj())
    return _gone(ref)


def async_generator():
    async def run():
        out = []
        async for x in _agen():
            ref = weakref.ref(x)
            del x
            out.append(_gone(ref))
        return out
    return _drive(run())


def async_generator_expression():
    async def run():
        out = []
        async for x in (Obj() async for _ in _agen()):
            ref = weakref.ref(x)
            del x
            out.append(_gone(ref))
        return out
    return _drive(run())


def still_held_by_the_body():
    """A body that keeps the object in a variable does hold it."""
    def body():
        kept = Obj()
        yield kept
        yield
    g = body()
    ref = weakref.ref(next(g))
    held = not _gone(ref)
    return held


def yielded_values_arrive():
    def body():
        r = yield 1
        r = yield (r, 2)
        r = yield from iter([r, 3])
        return r
    g = body()
    out = [next(g), g.send('s'), g.send('t'), next(g)]
    try:
        next(g)
    except StopIteration as e:
        out.append(e.value)
    return out


def yield_as_an_operand():
    def body():
        return [(yield 1) + (yield 2), (yield)]
    g = body()
    out = [next(g), g.send(10), g.send(20)]
    try:
        g.send(None)
    except StopIteration as e:
        out.append(e.value)
    return out


CHECKS = [
    ('generator', lambda: _each(_pops(3)), [True] * 3),
    ('two_yields', lambda: _each(_two_yields()), [True] * 2),
    ('yield_from', lambda: _each(_delegates()), [True] * 3),
    ('yield_from_twice', lambda: _each(_delegates_twice()), [True] * 3),
    ('yield_from_map', lambda: _each(_delegates_to_map()), [True] * 3),
    ('generator_expression', lambda: _each(Obj() for _ in range(3)), [True] * 3),
    ('by_next', by_next, (True, 2)),
    ('by_send', by_send, (True, True, ['a', 'b'])),
    ('by_throw', by_throw, (True, [])),
    ('sent_value', sent_value, True),
    ('async_generator', async_generator, [True] * 3),
    ('async_generator_expression', async_generator_expression, [True] * 3),
    ('still_held_by_the_body', still_held_by_the_body, True),
    ('yielded_values_arrive', yielded_values_arrive, [1, ('s', 2), 't', 3, None]),
    ('yield_as_an_operand', yield_as_an_operand, [1, 2, None, [30, None]]),
]

RESULTS = {}
for _name, _check, _expected in CHECKS:
    try:
        RESULTS[_name] = (_check(), _expected)
    except Exception as _e:
        RESULTS[_name] = (repr(_e), _expected)


def mismatches():
    return ['%s: %r, expected %r' % (name, got, expected)
            for name, (got, expected) in RESULTS.items() if got != expected]


if __name__ == '__main__':
    for _name, (_got, _expected) in RESULTS.items():
        if _got == _expected:
            print('OK', _name)
        else:
            print('FAIL', _name, repr(_got), 'expected', repr(_expected))
    sys.exit(1 if mismatches() else 0)
