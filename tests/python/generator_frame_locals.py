"""A generator's frame has all of the variables its body has bound (#3632).

The names an except clause, a loop or a try inside the body binds were missing
from f_locals: the name of an ``except ... as e'' always, and the others
whenever the code that binds them was not running.
"""
import asyncio
import inspect
import sys


def here():
    """The names of the caller's frame."""
    return sorted(sys._getframe(1).f_locals)


def fail():
    return 1 / 0


def handler(p):
    try:
        fail()
    except ZeroDivisionError as e:
        yield here()
        q = 1
        yield here()
    yield here()


def no_yield(p):
    try:
        fail()
    except ZeroDivisionError as e:
        names = here()
    yield names


def in_loop(p):
    for i in (1,):
        try:
            fail()
        except ZeroDivisionError as e:
            for j in (2,):
                yield here()


def nested(p):
    try:
        fail()
    except ZeroDivisionError as e:
        try:
            {}['x']
        except KeyError as k:
            yield here()
        yield here()


def star(p):
    try:
        raise ExceptionGroup('g', [ValueError()])
    except* ValueError as e:
        yield here()


def with_finally(p):
    try:
        try:
            fail()
        except ZeroDivisionError as e:
            a = 1
        finally:
            yield here()
    finally:
        yield here()


def after_loops(p):
    for i in (1, 2):
        a = i
    while True:
        b = 3
        break
    with open('/dev/null') as f:
        c = 4
    del f
    yield here()


def deleted(p):
    try:
        x = 1
        del x
        y = 2
    except ValueError:
        pass
    yield here()


def unbound(p):
    yield here()
    try:
        late = 1
    except ValueError:
        never = 2
    yield here()


def closure(p):
    try:
        shared = 1
    except ValueError:
        pass
    yield sorted(sys._getframe().f_locals)
    yield (lambda: shared)()


def inner_def(p):
    try:
        fail()
    except ZeroDivisionError as e:
        def inner(z):
            return here(), sorted(sys._getframe(1).f_locals)
        yield inner(1)


def values(p):
    for i in (1, 2):
        try:
            fail()
        except ZeroDivisionError as e:
            v = i * 10
            yield {k: x if type(x) is int else type(x).__name__
                   for k, x in sorted(sys._getframe().f_locals.items())}


def evaluated(p):
    try:
        fail()
    except ZeroDivisionError as e:
        q = 5
        look = eval
        yield type(eval('e', None)).__name__
        yield look('q + p')
    yield eval('q', None)
    yield sorted(look('locals()'))


def called_locals(p):
    f = locals
    try:
        fail()
    except ZeroDivisionError as e:
        q = 5
        yield sorted(f())
    yield sorted(f())


class Holder:
    def method(self, p):
        try:
            fail()
        except ZeroDivisionError as e:
            q = 1
            yield here()
        yield here()


def factory():
    outer = 1

    def g(p):
        try:
            fail()
        except ZeroDivisionError as e:
            q = outer
            yield here()
        yield here()
    return g


def recursive(n):
    if n:
        yield from recursive(n - 1)
    try:
        fail()
    except ZeroDivisionError as e:
        depth = n
        yield n, sys._getframe().f_locals['depth'], sorted(
            sys._getframe().f_locals)


def parked(p):
    try:
        fail()
    except ZeroDivisionError as e:
        a = 1
        yield
    b = 2
    got = yield
    yield a, b


def gi_frame():
    """The frame of a suspended generator."""
    g = parked(0)
    out = [sorted(g.gi_frame.f_locals)]
    next(g)
    out.append(sorted(g.gi_frame.f_locals))
    out.append(sorted(inspect.getgeneratorlocals(g)))
    next(g)
    out.append(sorted(g.gi_frame.f_locals))
    return out


def written():
    """A write through gi_frame reaches the variable."""
    g = parked(0)
    next(g)
    next(g)
    g.gi_frame.f_locals['a'] = 'new'
    g.gi_frame.f_locals['b'] = 'also'
    return g.gi_frame.f_locals['a'], next(g)


def kept():
    """A frame kept by the body goes on showing its variables."""
    def g(p):
        yield sys._getframe()
        try:
            fail()
        except ZeroDivisionError as e:
            a = 1
            yield
        yield
    it = g(0)
    frame = next(it)
    out = [sorted(frame.f_locals)]
    next(it)
    out.append(sorted(frame.f_locals))
    next(it)
    out.append(sorted(frame.f_locals))
    return out


def two():
    """Two of one generator function do not see each other's variables."""
    def g(p):
        for i in (p,):
            v = p
        yield
    a, b = g(1), g(2)
    next(a), next(b)
    return a.gi_frame.f_locals['v'], b.gi_frame.f_locals['v']


def coroutine():
    async def step():
        try:
            fail()
        except ZeroDivisionError as e:
            q = 1
            await asyncio.sleep(0)
            return here(), sorted(inspect.currentframe().f_locals)
    return asyncio.run(step())


def async_generator():
    async def g(p):
        try:
            fail()
        except ZeroDivisionError as e:
            q = 1
            yield here()
        yield here()

    async def main():
        return [x async for x in g(0)]
    return asyncio.run(main())


def expression():
    """A generator expression's variables are its own."""
    n = 1
    return [here_names for here_names in
            (sorted(k for k in sys._getframe().f_locals if k != '.0') for x in (1,) if n)]


def plain(p):
    """An ordinary function always had them."""
    try:
        fail()
    except ZeroDivisionError as e:
        q = 1
        first = here()
    return first, here()


CHECKS = {
    'handler': (lambda: list(handler(0)), [['e', 'p'], ['e', 'p', 'q'], ['p', 'q']]),
    'no yield': (lambda: list(no_yield(0)), [['e', 'p']]),
    'in loop': (lambda: list(in_loop(0)), [['e', 'i', 'j', 'p']]),
    'nested': (lambda: list(nested(0)), [['e', 'k', 'p'], ['e', 'p']]),
    'star': (lambda: list(star(0)), [['e', 'p']]),
    'finally': (lambda: list(with_finally(0)), [['a', 'p'], ['a', 'p']]),
    'after loops': (lambda: list(after_loops(0)), [['a', 'b', 'c', 'i', 'p']]),
    'deleted': (lambda: list(deleted(0)), [['p', 'y']]),
    'unbound': (lambda: list(unbound(0)), [['p'], ['late', 'p']]),
    'closure': (lambda: list(closure(0)), [['p', 'shared'], 1]),
    'inner def': (lambda: list(inner_def(0)), [(['z'], ['e', 'inner', 'p'])]),
    'values': (lambda: list(values(7)),
               [{'e': 'ZeroDivisionError', 'i': 1, 'p': 7, 'v': 10},
                {'e': 'ZeroDivisionError', 'i': 2, 'p': 7, 'v': 20}]),
    'evaluated': (lambda: list(evaluated(2)),
                  ['ZeroDivisionError', 7, 5, ['look', 'p', 'q']]),
    'locals': (lambda: list(called_locals(0)), [['e', 'f', 'p', 'q'], ['f', 'p', 'q']]),
    'method': (lambda: list(Holder().method(0)),
               [['e', 'p', 'q', 'self'], ['p', 'q', 'self']]),
    'factory': (lambda: list(factory()(0)),
                [['e', 'outer', 'p', 'q'], ['outer', 'p', 'q']]),
    'recursive': (lambda: list(recursive(2)),
                  [(n, n, ['depth', 'e', 'n']) for n in (0, 1, 2)]),
    'gi_frame': (gi_frame, [['p'], ['a', 'e', 'p'], ['a', 'e', 'p'], ['a', 'b', 'p']]),
    'written': (written, ('new', ('new', 'also'))),
    'kept': (kept, [['p'], ['a', 'e', 'p'], ['a', 'p']]),
    'two': (two, (1, 2)),
    'coroutine': (coroutine, (['e', 'q'], ['e', 'q'])),
    'async generator': (async_generator, [['e', 'p', 'q'], ['p', 'q']]),
    'expression': (expression, [['n', 'x']]),
    'plain': (lambda: plain(0), (['e', 'p', 'q'], ['first', 'p', 'q'])),
}


def value(check):
    try:
        return check()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


RESULTS = {}
for _n, (_check, _want) in CHECKS.items():
    _got = value(_check)
    RESULTS[_n] = (_got == _want) or ('got: ' + ascii(_got)[:300] + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', name, '' if got is True else got)
