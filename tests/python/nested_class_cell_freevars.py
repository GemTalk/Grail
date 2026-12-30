"""A def nested in a method, or a staticmethod, that uses ``super`` or ``__class__``.

CPython's symbol table makes ``__class__`` a free variable of every function
inside a class that loads ``super`` or ``__class__`` (PEP 3135), and it is
carried out through each enclosing function to the class body, which holds
the cell.  So such a function lists ``('__class__',)`` in ``co_freevars``
and holds the class in its ``__closure__``.  Grail did this for a method,
but a def nested in a method and a staticmethod answered ``() None``
(#3151).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import inspect
import sys


class Base:
    def m(self):
        return 'base'


class Sub(Base):
    def m(self):
        return super().m()

    def n(self):
        def inner(x):
            return super().zz
        return inner

    def reads_class(self):
        def inner():
            return __class__
        return inner

    def two_deep(self):
        def mid():
            def deep():
                return super().m
            return deep
        return mid

    def a_lambda(self):
        return lambda: super().m

    def explicit(self):
        return super(Sub, self).m()

    def plain(self):
        def inner():
            return 1
        return inner

    def its_own_class(self):
        class Inner(Base):
            def m(self):
                return super().m()
        def outer_fn():
            return Inner
        return outer_fn

    @staticmethod
    def s():
        return super().q

    @staticmethod
    def st_nested():
        def inner():
            return __class__
        return inner

    @classmethod
    def c(cls):
        return super().m


def describe(f):
    closure = f.__closure__
    return (f.__code__.co_freevars,
            None if closure is None else [
                c.cell_contents.__name__ if isinstance(c.cell_contents, type)
                else c.cell_contents for c in closure])


def a_nested_def():
    return describe(Sub().n())


def a_nested_def_reading_class():
    f = Sub().reads_class()
    return describe(f), f() is Sub


def two_levels_down():
    mid = Sub().two_deep()
    return describe(mid), describe(mid())


def a_lambda_in_a_method():
    return describe(Sub().a_lambda())


def a_staticmethod():
    return describe(Sub.s), describe(Sub.__dict__['s'].__func__)


def a_def_in_a_staticmethod():
    f = Sub.st_nested()
    return describe(f), f() is Sub, describe(Sub.st_nested)


def a_method_and_a_classmethod():
    return describe(Sub.m), describe(Sub.c), describe(Sub.n)


def an_explicit_super():
    return describe(Sub.explicit), Sub().explicit()


def no_use_no_cell():
    return describe(Sub().plain()), describe(Sub.plain)


def a_nested_class_has_its_own():
    return describe(Sub().its_own_class()), describe(Sub.its_own_class)


def getclosurevars_sees_it():
    cv = inspect.getclosurevars(Sub().n())
    return {k: (v.__name__ if isinstance(v, type) else v) for k, v in cv.nonlocals.items()}


def in_a_method_local_class():
    v = 5

    class U(Base):
        def m(self):
            def inner():
                return super().m, v
            return inner
    return describe(U().m())[0]


RESULTS = {}
for _f in (a_nested_def, a_nested_def_reading_class, two_levels_down,
           a_lambda_in_a_method, a_staticmethod, a_def_in_a_staticmethod,
           a_method_and_a_classmethod, an_explicit_super, no_use_no_cell,
           a_nested_class_has_its_own, getclosurevars_sees_it,
           in_a_method_local_class):
    try:
        RESULTS[_f.__name__] = _f()
    except Exception as _e:
        RESULTS[_f.__name__] = 'raised %s: %s' % (type(_e).__name__, _e)


EXPECTED = {
    'a_nested_def': (('__class__',), ['Sub']),
    'a_nested_def_reading_class': ((('__class__',), ['Sub']), True),
    'two_levels_down': ((('__class__',), ['Sub']), (('__class__',), ['Sub'])),
    'a_lambda_in_a_method': (('__class__',), ['Sub']),
    'a_staticmethod': ((('__class__',), ['Sub']), (('__class__',), ['Sub'])),
    'a_def_in_a_staticmethod': ((('__class__',), ['Sub']), True, (('__class__',), ['Sub'])),
    'a_method_and_a_classmethod': ((('__class__',), ['Sub']), (('__class__',), ['Sub']), (('__class__',), ['Sub'])),
    'an_explicit_super': ((('__class__',), ['Sub']), 'base'),
    'no_use_no_cell': (((), None), ((), None)),
    'a_nested_class_has_its_own': ((('Inner',), ['Inner']), ((), None)),
    'getclosurevars_sees_it': {'__class__': 'Sub'},
    'in_a_method_local_class': ('__class__', 'v'),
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
