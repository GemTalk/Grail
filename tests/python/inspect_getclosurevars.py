"""Fixture: ``inspect.getclosurevars`` (#2444).

Grail's own ``inspect`` had no ``getclosurevars``.  Its ``nonlocals`` come
from ``__code__.co_freevars`` and ``__closure__``, which Grail reports for a
nested function's free variables and, since #2428, for a method's class cell.

Every expectation is CPython 3.14's, verified by running this file directly.

KNOWN holds CPython's answer where Grail does not give it yet, kept out of
DISAGREEMENTS: the ``globals``, ``builtins`` and ``unbound`` fields.  CPython
finds those names in the code's bytecode (LOAD_GLOBAL and LOAD_ATTR), and a
Grail code object has no bytecode and no ``co_names``, so they come back
empty.

* ``method``: the issue's repro -- a method using zero-argument super().
* ``closure``: the issue's other repro -- a nested function over ``x``.
* ``bound``: a bound method is unwrapped to its function.
* ``several``: several free variables, in co_freevars order.
* ``property_setter``: a property setter using super() (#2445).
* ``plain_method``: a method closing over nothing.
* ``not_a_function``: a builtin is refused with TypeError.
* ``field_names``: the namedtuple's fields.
"""

import inspect

r = {}


def rec(k, fn):
    try:
        r[k] = fn()
    except BaseException as e:
        r[k] = '%s: %s' % (type(e).__name__, e)


class Base:
    def f(self):
        return 'Base'

    @property
    def p(self):
        return 'p'

    @p.setter
    def p(self, v):
        pass


class D(Base):
    def f(self):
        return 'D' + super().f()

    def plain(self):
        return 1

    @property
    def p(self):
        return 'D.p'

    @p.setter
    def p(self, v):
        return super().p


def outer():
    x = 1

    def g():
        return x + len('')
    return g


def outer_several():
    b, a = 'b', 'a'
    c = [3]

    def h():
        return (a, b, c)
    return h


def _method():
    return inspect.getclosurevars(D.f).nonlocals == {'__class__': D}


def _closure():
    return inspect.getclosurevars(outer()).nonlocals


def _bound():
    return inspect.getclosurevars(D().f).nonlocals == {'__class__': D}


def _several():
    h = outer_several()
    return (h.__code__.co_freevars, inspect.getclosurevars(h).nonlocals)


def _property_setter():
    return (inspect.getclosurevars(D.p.fset).nonlocals == {'__class__': D},
            inspect.getclosurevars(D.p.fget).nonlocals)


def _plain_method():
    return inspect.getclosurevars(D.plain).nonlocals


def _not_a_function():
    try:
        inspect.getclosurevars(len)
    except TypeError as e:
        return 'TypeError', 'is not a Python function' in str(e)
    return 'no error'


def _field_names():
    cv = inspect.getclosurevars(outer())
    return type(cv).__name__, cv._fields


def _closure_globals():
    cv = inspect.getclosurevars(outer())
    return cv.globals, sorted(cv.builtins), cv.unbound


def _method_globals():
    cv = inspect.getclosurevars(D.f)
    return cv.globals, sorted(cv.builtins), sorted(cv.unbound)


rec('method', _method)
rec('closure', _closure)
rec('bound', _bound)
rec('several', _several)
rec('property_setter', _property_setter)
rec('plain_method', _plain_method)
rec('not_a_function', _not_a_function)
rec('field_names', _field_names)
rec('closure_globals', _closure_globals)
rec('method_globals', _method_globals)


EXPECTED = {
    'method': True,
    'closure': {'x': 1},
    'bound': True,
    'several': (('a', 'b', 'c'), {'a': 'a', 'b': 'b', 'c': [3]}),
    'property_setter': (True, {}),
    'plain_method': {},
    'not_a_function': ('TypeError', True),
    'field_names': ('ClosureVars', ('nonlocals', 'globals', 'builtins', 'unbound')),
}

KNOWN = {
    'closure_globals': ({}, ['len'], set()),
    'method_globals': ({}, ['super'], []),
}
KNOWN_DISAGREEING = sorted(k for k in KNOWN if r.get(k, '<missing>') != KNOWN[k])

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS,
    sorted(r) == sorted(list(EXPECTED) + list(KNOWN)))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-20s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    for key in KNOWN:
        actual = r.get(key, '<missing>')
        print('%-5s %-20s -> %r' % ('OK' if actual == KNOWN[key] else 'KNOWN', key, actual))
    print(SUMMARY)
