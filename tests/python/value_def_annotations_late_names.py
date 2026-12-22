"""A class-body def built as a value reads a later class binding in its annotations.

A def in a class-body ``if``, ``try``, loop or ``with`` is built where it stands,
as a value, not as a method.  CPython evaluates any def's annotations lazily, in
a scope that sees the class namespace: a name the class binds anywhere is read
from it first, then from the globals and builtins.  Grail read a value def's
annotations as class-body values, decided at compile time from what the body
had bound BEFORE the def, so a name bound after it was read from the module: a
nested class defined later was a NameError, and a class attribute bound later
read the module's binding (#2998).  A method's annotations already read the
class first.

Annotations are evaluated through ``__annotate__(1)`` where a check needs a
fresh evaluation, since ``__annotations__`` keeps the first answer.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import contextlib
import sys


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


def names(d):
    return {k: getattr(v, '__qualname__', v) for k, v in d.items()}


RESULTS = {}

Z = 'module'
Mod2 = 'module'
Early = 'module'


class C:
    if True:
        def in_if(self, x: Later, y: Y) -> R: pass
    try:
        def in_try(self, x: Later) -> R: pass
    except Exception:
        pass
    for _i in range(1):
        def in_loop(self, x: Later): pass
    with contextlib.nullcontext():
        def in_with(self, x: Later): pass
    def method(self, x: Later, y: Y) -> R: pass
    class Later: pass
    Y = int
    R = str


RESULTS['in an if'] = observe(lambda: names(C.in_if.__annotations__))
RESULTS['in a try'] = observe(lambda: names(C.in_try.__annotations__))
RESULTS['in a loop'] = observe(lambda: names(C.in_loop.__annotations__))
RESULTS['in a with'] = observe(lambda: names(C.in_with.__annotations__))
RESULTS['a method, for comparison'] = observe(lambda: names(C.method.__annotations__))


class D:
    if True:
        def f(self, x: Z): pass
    Z = 'class'


RESULTS['a later class attribute over a module name'] = observe(lambda: D.f.__annotations__)


class E:
    Early = 'early'
    if True:
        def f(self, x: Early): pass
    Early = 'late'


RESULTS['an earlier class attribute rebound later'] = observe(lambda: E.f.__annotations__)


class F:
    if True:
        def f(self, x: Z): pass
    mid = f.__annotate__(1)['x']
    Z = 'class'


RESULTS['evaluated before the binding, then after'] = observe(
    lambda: (F.mid, F.f.__annotate__(1)['x']))


class G:
    Z = 'class'
    if True:
        def f(self, x: Z): pass
    del Z


RESULTS['a class binding deleted later'] = observe(lambda: G.f.__annotations__)


def outer_binds():
    T = 'local'

    class H:
        if True:
            def f(self, x: T): pass
        T = 'class'
    return H.f.__annotations__


RESULTS["the class's binding over the enclosing function's"] = observe(outer_binds)


def outer_only():
    T = 'local'

    class H:
        if True:
            def f(self, x: T): pass
    return H.f.__annotations__


RESULTS["the enclosing function's binding when the class has none"] = observe(outer_only)


class I:
    if True:
        def f(self, x: g): pass
    def g(self): pass


RESULTS['a later sibling def'] = observe(lambda: names(I.f.__annotations__))


class J:
    if True:
        def f(self, x: (lambda: Mod2)()): pass
    Mod2 = 'class'


RESULTS['a lambda in the annotation does not see the class'] = observe(lambda: J.f.__annotations__)


class K:
    if True:
        @staticmethod
        def f(x: Later) -> Later: pass
    class Later: pass


RESULTS['a staticmethod'] = observe(lambda: names(K.f.__annotations__))


def exec_made():
    ns = {}
    exec("class L:\n"
         "    if True:\n"
         "        def f(self, x: Late): pass\n"
         "    Late = 1\n", ns)
    return ns['L'].f.__annotations__


RESULTS['a class exec made'] = observe(exec_made)


class M:
    if True:
        def f(self, x: Missing): pass


RESULTS['a name bound nowhere'] = observe(lambda: M.f.__annotations__)

EXPECTED = {
    'in an if': {'x': 'C.Later', 'y': 'int', 'return': 'str'},
    'in a try': {'x': 'C.Later', 'return': 'str'},
    'in a loop': {'x': 'C.Later'},
    'in a with': {'x': 'C.Later'},
    'a method, for comparison': {'x': 'C.Later', 'y': 'int', 'return': 'str'},
    'a later class attribute over a module name': {'x': 'class'},
    'an earlier class attribute rebound later': {'x': 'late'},
    'evaluated before the binding, then after': ('module', 'class'),
    'a class binding deleted later': {'x': 'module'},
    "the class's binding over the enclosing function's": {'x': 'class'},
    "the enclosing function's binding when the class has none": {'x': 'local'},
    'a later sibling def': {'x': 'I.g'},
    'a lambda in the annotation does not see the class': {'x': 'module'},
    'a staticmethod': {'x': 'K.Later', 'return': 'K.Later'},
    'a class exec made': {'x': 1},
    'a name bound nowhere': "raised NameError: name 'Missing' is not defined",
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
