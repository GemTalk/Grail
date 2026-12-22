"""The annotations of a def a class body builds as a value read the class
namespace first, as every class-body def's do.

A def in a class-body ``if``, ``try``, loop or ``with`` is built as a value.
On the IR arm its annotations were compiled as reads in the def's own body,
which skips the class, so ``def f(self, x: Inner)`` in a class-body ``if``
raised NameError for ``Inner`` as soon as its annotations were asked for, and
singledispatch's annotation form refused it as an unresolved forward
reference (#2997).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import annotationlib
import functools
import sys


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


def names(function):
    """The annotations, each value shown by name so the result is a literal."""
    return {k: getattr(v, '__qualname__', repr(v))
            for k, v in annotationlib.get_annotations(function).items()}


RESULTS = {}
Shadowed = str
ModuleOnly = bytes


class InAnIf:
    class Inner:
        pass
    X = int
    Shadowed = float

    if True:
        def attribute(self, y: X): pass
        def nested_class(self, x: Inner): pass
        def returns(self) -> Inner: pass
        def shadows_the_module(self, x: Shadowed): pass
        def module_only(self, x: ModuleOnly): pass
        def every_kind(self, a: X, /, b: X, *c: X, d: X, **e: X) -> X: pass
        def in_an_expression(self, x: list[Inner], y: X | None): pass

    if True:
        class Conditional:
            pass

        def a_class_of_the_same_if(self, x: Conditional): pass


for name in ['attribute', 'nested_class', 'returns', 'shadows_the_module', 'module_only',
             'every_kind', 'a_class_of_the_same_if']:
    RESULTS['in an if: ' + name] = observe(lambda: names(getattr(InAnIf, name)))

def in_an_expression():
    ann = annotationlib.get_annotations(InAnIf.in_an_expression)
    x, y = ann['x'], ann['y']
    return x.__origin__.__name__, x.__args__[0].__qualname__, [a.__name__ for a in y.__args__]


RESULTS['in an if: in_an_expression'] = observe(in_an_expression)


class InATry:
    X = int
    try:
        def f(self, y: X): pass
    finally:
        pass


class InALoop:
    X = int
    for i in range(1):
        def f(self, y: X): pass


class Ctx:
    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False


class InAWith:
    X = int
    with Ctx():
        def f(self, y: X): pass


RESULTS['in a try'] = observe(lambda: names(InATry.f))
RESULTS['in a loop'] = observe(lambda: names(InALoop.f))
RESULTS['in a with'] = observe(lambda: names(InAWith.f))


class AsAMethod:
    class Inner:
        pass
    X = int

    def f(self, x: Inner, y: X): pass


RESULTS['a method, for comparison'] = observe(lambda: names(AsAMethod.f))


def dispatch():
    class Dispatch:
        class Inner:
            pass

        if True:
            @functools.singledispatchmethod
            def kind(self, x):
                return 'default'

            @kind.register
            def for_inner(self, x: Inner):
                return 'Inner'

    return [Dispatch().kind(Dispatch.Inner()), Dispatch().kind(1)]


RESULTS['singledispatchmethod annotation form'] = observe(dispatch)


EXPECTED = {
    'in an if: attribute': {'y': 'int'},
    'in an if: nested_class': {'x': 'InAnIf.Inner'},
    'in an if: returns': {'return': 'InAnIf.Inner'},
    'in an if: shadows_the_module': {'x': 'float'},
    'in an if: module_only': {'x': 'bytes'},
    'in an if: every_kind': {'b': 'int', 'a': 'int', 'c': 'int', 'd': 'int', 'e': 'int', 'return': 'int'},
    'in an if: a_class_of_the_same_if': {'x': 'InAnIf.Conditional'},
    'in an if: in_an_expression': ('list', 'InAnIf.Inner', ['int', 'NoneType']),
    'in a try': {'y': 'int'},
    'in a loop': {'y': 'int'},
    'in a with': {'y': 'int'},
    'a method, for comparison': {'x': 'AsAMethod.Inner', 'y': 'int'},
    'singledispatchmethod annotation form': ['Inner', 'default'],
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
