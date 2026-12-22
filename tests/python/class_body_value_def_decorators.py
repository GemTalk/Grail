"""A decorator over @classmethod or @staticmethod gets the classmethod or
staticmethod, wherever in a class body the def stands.

``@deco @classmethod def f`` is ``deco(classmethod(f))``.  A def in a
class-body ``if``, ``try``, loop or ``with``, or one whose name the body
declares ``global`` or ``nonlocal``, is built as a value, and there Grail
applied every other decorator first and wrapped the result in the classmethod
or staticmethod last.  So ``deco`` was handed the bare function,
``@make.register(int) @classmethod def f`` registered a function that was then
called without its class, and ``@singledispatchmethod @classmethod def make``
became a classmethod with no ``register``.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
from functools import singledispatchmethod


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


RESULTS = {}
seen = []


def deco(f):
    seen.append(type(f).__name__)
    return f


def replace(f):
    return 42


def kind(cls, name):
    return type(cls.__dict__[name]).__name__


def in_an_if():
    del seen[:]

    class C:
        if True:
            @deco
            @classmethod
            def f(cls):
                return cls.__name__

            @deco
            @staticmethod
            def g(x):
                return x

            @classmethod
            @deco
            def h(cls):
                return cls.__name__

    return list(seen), C.f(), C().g(5), C.h(), kind(C, 'f'), kind(C, 'g'), kind(C, 'h')


RESULTS['in an if'] = observe(in_an_if)


def in_a_try():
    del seen[:]

    class C:
        try:
            @deco
            @classmethod
            def f(cls):
                return cls.__name__
        finally:
            pass

    return list(seen), C.f(), kind(C, 'f')


RESULTS['in a try'] = observe(in_a_try)


def in_a_loop():
    del seen[:]

    class C:
        for i in range(1):
            @deco
            @staticmethod
            def g(x):
                return x * 2

    return list(seen), C.g(4), C().g(4), kind(C, 'g')


RESULTS['in a loop'] = observe(in_a_loop)


class Ctx:
    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False


def in_a_with():
    del seen[:]

    class C:
        with Ctx():
            @deco
            @classmethod
            def f(cls):
                return cls.__name__

    return list(seen), C.f(), kind(C, 'f')


RESULTS['in a with'] = observe(in_a_with)


def between_two():
    del seen[:]

    def outer(f):
        seen.append('outer ' + type(f).__name__)
        return f

    def inner(f):
        seen.append('inner ' + type(f).__name__)
        return f

    class C:
        if True:
            @outer
            @classmethod
            @inner
            def f(cls):
                return cls.__name__

    return list(seen), C.f(), kind(C, 'f')


RESULTS['between two decorators'] = observe(between_two)


def replaced():
    class C:
        if True:
            @replace
            @classmethod
            def r(cls):
                return 'r'

            @replace
            @staticmethod
            def s():
                return 's'

    return (kind(C, 'r'), kind(C, 's'),
            observe(lambda: repr(C.r)), observe(lambda: repr(C.s)))


RESULTS['a decorator that replaces it'] = observe(replaced)


def alone():
    class C:
        if True:
            @classmethod
            def k(cls):
                return cls.__name__

            @staticmethod
            def t(x):
                return x

    return (C.k(), C().t(3), kind(C, 'k'), kind(C, 't'),
            type(C.__dict__['k'].__func__).__name__,
            type(C.__dict__['t'].__func__).__name__)


RESULTS['alone, wrapped once'] = observe(alone)


def single_dispatch():
    class Base:
        if True:
            @singledispatchmethod
            @classmethod
            def make(cls, value):
                return 'default', cls.__name__

            @make.register(int)
            @classmethod
            def make_int(cls, value):
                return 'int', cls.__name__

            @singledispatchmethod
            @staticmethod
            def plain(value):
                return 'default'

            @plain.register(int)
            @staticmethod
            def plain_int(value):
                return 'int'

    class Derived(Base):
        pass

    return (Base.make(1), Base.make('s'), Derived.make(1), Base().make(1),
            Base.plain(1), Base().plain(1), Base.plain('s'), kind(Base, 'make'))


RESULTS['singledispatchmethod'] = observe(single_dispatch)


def declared_global():
    del seen[:]

    class C:
        global wrapped_global

        @deco
        @classmethod
        def wrapped_global(cls):
            return 'g'

    return list(seen), type(wrapped_global).__name__, 'wrapped_global' in C.__dict__


RESULTS['a def declared global'] = observe(declared_global)


def declared_nonlocal():
    del seen[:]
    wrapped_nonlocal = None

    class C:
        nonlocal wrapped_nonlocal

        @deco
        @staticmethod
        def wrapped_nonlocal(x):
            return x

    return list(seen), type(wrapped_nonlocal).__name__, wrapped_nonlocal.__func__(7)


RESULTS['a def declared nonlocal'] = observe(declared_nonlocal)


def init_subclass():
    log = []

    class Explicit:
        if True:
            @classmethod
            def __init_subclass__(cls, **kw):
                log.append(('explicit', cls.__name__))

    class Implicit:
        if True:
            def __init_subclass__(cls, **kw):
                log.append(('implicit', cls.__name__))

    class A(Explicit):
        pass

    class B(Implicit):
        pass

    return (log, kind(Explicit, '__init_subclass__'), kind(Implicit, '__init_subclass__'),
            type(Explicit.__dict__['__init_subclass__'].__func__).__name__)


RESULTS['__init_subclass__, explicit and implicit'] = observe(init_subclass)


def new():
    class Explicit:
        if True:
            @staticmethod
            def __new__(cls, value):
                o = object.__new__(cls)
                o.value = value
                return o

    class Implicit:
        if True:
            def __new__(cls, value):
                o = object.__new__(cls)
                o.value = value * 2
                return o

    return (Explicit(3).value, Implicit(3).value,
            kind(Explicit, '__new__'), kind(Implicit, '__new__'))


RESULTS['__new__, explicit and implicit'] = observe(new)


EXPECTED = {
    'in an if': (['classmethod', 'staticmethod', 'function'], 'C', 5, 'C', 'classmethod', 'staticmethod', 'classmethod'),
    'in a try': (['classmethod'], 'C', 'classmethod'),
    'in a loop': (['staticmethod'], 8, 8, 'staticmethod'),
    'in a with': (['classmethod'], 'C', 'classmethod'),
    'between two decorators': (['inner function', 'outer classmethod'], 'C', 'classmethod'),
    'a decorator that replaces it': ('int', 'int', '42', '42'),
    'alone, wrapped once': ('C', 3, 'classmethod', 'staticmethod', 'function', 'function'),
    'singledispatchmethod': (('int', 'Base'), ('default', 'Base'), ('int', 'Derived'), ('int', 'Base'), 'int', 'int', 'default', 'singledispatchmethod'),
    'a def declared global': (['classmethod'], 'classmethod', False),
    'a def declared nonlocal': (['staticmethod'], 'staticmethod', 7),
    '__init_subclass__, explicit and implicit': ([('explicit', 'A'), ('implicit', 'B')], 'classmethod', 'classmethod', 'function'),
    '__new__, explicit and implicit': (3, 6, 'staticmethod', 'staticmethod'),
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
