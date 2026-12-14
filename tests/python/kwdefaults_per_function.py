"""Fixture: every function a nested def makes has its OWN __kwdefaults__.

A nested ``def f(*, k=v)`` builds a fresh one-slot cell of keyword-only
defaults each time the def runs, and the function's body binds from it.  Grail
found that cell for ``f.__kwdefaults__`` through a record kept once per def
SITE -- the first function's -- so every later function read the first one's
defaults, and assigning or deleting them changed the first function's calls
instead of its own, while its own calls went on binding its original values.

The checks below work on the SECOND and later functions a def makes, which is
where that showed, and then check the first one was left alone.  Every EXPECTED
value is what CPython 3.14 prints (``--emit``).
"""

import asyncio
import functools
import inspect
import sys

r = {}


def _try(thunk):
    try:
        return ('ok', thunk())
    except BaseException as e:
        return (type(e).__name__, str(e))


def outer(v):
    def f(*, k=v):
        return k
    return f


first, second = outer(1), outer(2)
r['a later function reads its own defaults'] = _try(
    lambda: (first.__kwdefaults__, second(), second.__kwdefaults__))

f3, f4 = outer(3), outer(4)
f4.__kwdefaults__ = {'k': 40}
r['assigning one changes its calls and no other'] = _try(
    lambda: (f3(), f3.__kwdefaults__, f4(), f4.__kwdefaults__))

f5, f6 = outer(5), outer(6)
del f6.__kwdefaults__['k']
r['deleting a key makes only that one require it'] = _try(
    lambda: (f5(), f5.__kwdefaults__, f6.__kwdefaults__, _try(f6)))

f7, f8 = outer(7), outer(8)
del f8.__kwdefaults__
r['deleting __kwdefaults__ clears only that one'] = _try(
    lambda: (f7(), f7.__kwdefaults__, f8.__kwdefaults__, _try(f8)))

def _mutate_what_was_read():
    later = outer(9)
    read = later.__kwdefaults__
    read['k'] = 99
    return (later(), later.__kwdefaults__ is read)


r['the dict read back is the one calls bind from'] = _try(_mutate_what_was_read)

r['the first function is untouched by all of that'] = _try(
    lambda: (first(), first.__kwdefaults__))


def plain_outer():
    def g(a):
        return a
    return g


g1, g2 = plain_outer(), plain_outer()
g2.__kwdefaults__ = {'x': 1}
r['with no keyword-only parameters, assigning one sets only that one'] = _try(
    lambda: (g1.__kwdefaults__, g2.__kwdefaults__, g2(5)))


def mixed_outer(v, w):
    def m(a, b=w, *, k=v, j):
        return (a, b, k, j)
    return m


m1, m2 = mixed_outer(1, 10), mixed_outer(2, 20)
r['beside positional defaults, and in the signature'] = _try(lambda: (
    m2(0, j=0), m2.__defaults__, m2.__kwdefaults__, str(inspect.signature(m1)),
    str(inspect.signature(m2))))


def closure_outer(v):
    x = v * 100

    def c(*, k=v):
        return (k, x)
    return c


c1, c2 = closure_outer(1), closure_outer(2)
c2.__kwdefaults__ = {'k': 22}
r['a closure'] = _try(lambda: (c1(), c1.__kwdefaults__, c2(), c2.__kwdefaults__))


def gen_outer(v):
    def gen(*, k=v):
        yield k
    return gen


h1, h2 = gen_outer(1), gen_outer(2)
h2.__kwdefaults__ = {'k': 20}
r['a generator function'] = _try(lambda: (
    list(h1()), h1.__kwdefaults__, list(h2()), h2.__kwdefaults__))


def async_outer(v):
    async def a(*, k=v):
        return k
    return a


a1, a2 = async_outer(1), async_outer(2)
a2.__kwdefaults__ = {'k': 20}
r['a coroutine function'] = _try(lambda: (
    asyncio.run(a1()), a1.__kwdefaults__, asyncio.run(a2()), a2.__kwdefaults__))


def loop_outer():
    made = []
    for i in range(3):
        def each(*, k=i):
            return k
        made.append(each)
    return made


r['one def run in a loop'] = _try(
    lambda: [(f(), f.__kwdefaults__) for f in loop_outer()])

_source = compile('def ex(*, k=K): return k', '<kwdefaults>', 'exec')
_g1, _g2 = {'K': 1}, {'K': 2}
exec(_source, _g1)
exec(_source, _g2)
_g2['ex'].__kwdefaults__ = {'k': 20}
r['one compiled def exec()d twice'] = _try(lambda: (
    _g1['ex'](), _g1['ex'].__kwdefaults__, _g2['ex'](), _g2['ex'].__kwdefaults__))


def wraps_outer(v):
    def inner(*, k=v):
        return k

    @functools.wraps(inner)
    def wrapper(*args, **kw):
        return inner(*args, **kw)
    return wrapper


w1, w2 = wraps_outer(1), wraps_outer(2)
r['a functools.wraps wrapper reports the wrapped one'] = _try(lambda: (
    w2(), w2.__kwdefaults__, w2.__wrapped__.__kwdefaults__,
    str(inspect.signature(w2))))


def lambda_outer(v):
    return lambda *, k=v: k


l1, l2 = lambda_outer(1), lambda_outer(2)
r["a lambda's keyword-only defaults"] = _try(
    lambda: (l1(), l1.__kwdefaults__, l2(), l2.__kwdefaults__))

EXPECTED = {
    'a later function reads its own defaults': ('ok', ({'k': 1}, 2, {'k': 2})),
    'assigning one changes its calls and no other': ('ok', (3, {'k': 3}, 40, {'k': 40})),
    'deleting a key makes only that one require it': ('ok', (5, {'k': 5}, {}, ('TypeError', "outer.<locals>.f() missing 1 required keyword-only argument: 'k'"))),
    'deleting __kwdefaults__ clears only that one': ('ok', (7, {'k': 7}, None, ('TypeError', "outer.<locals>.f() missing 1 required keyword-only argument: 'k'"))),
    'the dict read back is the one calls bind from': ('ok', (99, True)),
    'the first function is untouched by all of that': ('ok', (1, {'k': 1})),
    'with no keyword-only parameters, assigning one sets only that one': ('ok', (None, {'x': 1}, 5)),
    'beside positional defaults, and in the signature': ('ok', ((0, 20, 2, 0), (20,), {'k': 2}, '(a, b=10, *, k=1, j)', '(a, b=20, *, k=2, j)')),
    'a closure': ('ok', ((1, 100), {'k': 1}, (22, 200), {'k': 22})),
    'a generator function': ('ok', ([1], {'k': 1}, [20], {'k': 20})),
    'a coroutine function': ('ok', (1, {'k': 1}, 20, {'k': 20})),
    'one def run in a loop': ('ok', [(0, {'k': 0}), (1, {'k': 1}), (2, {'k': 2})]),
    'one compiled def exec()d twice': ('ok', (1, {'k': 1}, 20, {'k': 20})),
    'a functools.wraps wrapper reports the wrapped one': ('ok', (2, None, {'k': 2}, '(*, k=2)')),
}

# A lambda keeps each keyword-only default in a temp of its own rather than in
# a cell, and has no __kwdefaults__ to report: CPython answers
# ('ok', (1, {'k': 1}, 2, {'k': 2})).  This is Grail's answer, not CPython's.
KNOWN_DIVERGENCES = {
    "a lambda's keyword-only defaults": ('ok', (1, None, 2, None)),
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
# What the SUnit peer asserts for the divergence: Grail still answers it.
DIVERGING = '%d of %d diverging as Grail diverges' % (
    sum(r.get(k) == v for k, v in KNOWN_DIVERGENCES.items()),
    len(KNOWN_DIVERGENCES))
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS,
    sorted(r) == sorted(list(EXPECTED) + list(KNOWN_DIVERGENCES)))


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for key, value in r.items():
            print('    %r: %r,' % (key, value))
        raise SystemExit
    for key in EXPECTED:
        actual = r[key]
        ok = actual == EXPECTED[key]
        print('%-5s %-66s -> %s' % ('OK' if ok else 'FAIL', key,
                                    'as expected' if ok else repr(actual)))
    for key, expected in KNOWN_DIVERGENCES.items():
        actual = r[key]
        print('%-5s %-66s -> %r' % ('OK' if actual == expected else 'XFAIL',
                                    key, actual))
    print(SUMMARY)
