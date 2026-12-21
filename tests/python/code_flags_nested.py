"""``CO_NESTED`` in ``co_flags``: set when a function's scope is nested.

CPython sets ``CO_NESTED`` (0x10) on the code of a def or lambda whose scope
sits inside a function-like one: a def, a lambda, a comprehension, or an
annotation scope (type parameters, an annotation, a type alias's value). A
class body passes the bit on, so the methods of a class defined in a function
have it and those of a module-level class do not.

Grail decided it by the form a def compiles to, not by where it stands. Methods
of a class defined in a function lacked it, because they compile as methods.
Module-level defs in an ``if``, a ``try``, a ``for`` or a ``with``, and a def
run by ``exec``, had it, because they compile as closures. Lambdas looked for
``<locals>`` in their qualname, which a comprehension, an annotation and a
generic class's body do not add (#2909).

The same scope walk decides ``CO_METHOD``. A lambda in a class's variable
annotation runs in an annotation scope, not the class body, so it has no
``CO_METHOD``.

Generator expressions are not checked: their code objects are #2822.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

CO_NESTED = 0x10
CO_METHOD = 0x8000000


def nested(f):
    return f.__code__.co_flags & CO_NESTED


def top():
    pass


if True:
    def in_if():
        pass
try:
    def in_try():
        pass
except Exception:
    pass
for _i in range(1):
    def in_for():
        pass
with open(__file__) as _f:
    def in_with():
        pass


class C:
    def m(self):
        pass

    if True:
        def m_if(self):
            pass

    lam = lambda self: 0

    class I:
        def im(self):
            pass

    y: (lambda: 0) = 2


def make_local_class():
    class D:
        def m(self):
            pass

        @staticmethod
        def s():
            pass

        async def a(self):
            pass

        def g(self):
            yield

        lam = lambda self: 0

        class E:
            def em(self):
                pass

    def inner():
        pass
    return D, inner


def gen[T]():
    pass


class G[T]:
    def gm(self):
        pass

    lam = lambda self: 0


def outer_gen[T]():
    def ig():
        pass
    return ig


class K:
    def km[T](self):
        pass


def with_default(x=lambda: 0):
    return x


def generic_with_default[T](x=lambda: 0):
    return x


def annotated(x: (lambda: 0)):
    pass


type Alias = lambda: 0

x: (lambda: 0) = 1

module_lambda = lambda: 0
comprehension_lambda = [lambda: 0 for i in range(1)][0]
genexp_lambda = next(lambda: 0 for i in range(1))

if True:
    async def coroutine_in_if():
        pass

    def generator_in_if():
        yield


def make_coroutines():
    async def co():
        pass

    def ge():
        yield
    return co, ge


def code_matches(fn):
    # cr_code / gi_code is the function's own __code__ in CPython.
    obj = fn()
    try:
        code = obj.cr_code if hasattr(obj, 'cr_code') else obj.gi_code
        return code.co_flags & CO_NESTED, nested(fn)
    finally:
        obj.close()


def exec_defs():
    ns = {}
    exec('def e(): pass\nclass X:\n    def m(self): pass\n', ns)
    return nested(ns['e']), nested(ns['X'].m)


def _results():
    out = {}
    checks = {
        'module_defs': lambda: [nested(f) for f in (top, in_if, in_try, in_for, in_with)],
        'module_class': lambda: [nested(f) for f in (C.m, C.m_if, C.lam, C.I.im)],
        'local_class': lambda: (lambda D, inner: [
            nested(f) for f in (D.m, D.s, D.a, D.g, D.lam, D.E.em)])(*make_local_class()),
        'nested_def': lambda: nested(make_local_class()[1]),
        'generics': lambda: [nested(f) for f in (gen, G.gm, G.lam, outer_gen(), K.km)],
        'lambda_in_a_default': lambda: [nested(with_default()), nested(generic_with_default())],
        'lambda_in_a_comprehension': lambda: [nested(comprehension_lambda), nested(genexp_lambda)],
        'module_lambda': lambda: nested(module_lambda),
        'lambda_in_an_annotation': lambda: [
            nested(annotated.__annotations__['x']),
            nested(C.__annotations__['y']),
            nested(sys.modules[__name__].__annotations__['x']),
            nested(Alias.__value__)],
        'annotation_lambda_is_no_method': lambda: bool(
            C.__annotations__['y'].__code__.co_flags & CO_METHOD),
        'exec_defs': exec_defs,
        'coroutine_code_matches': lambda: [
            code_matches(f) for f in (coroutine_in_if, generator_in_if) + make_coroutines()],
        'local_class_method_flags': lambda: make_local_class()[0].m.__code__.co_flags,
    }
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'module_defs': [0, 0, 0, 0, 0],
    'module_class': [0, 0, 0, 0],
    'local_class': [16, 16, 16, 16, 16, 16],
    'nested_def': 16,
    'generics': [16, 16, 16, 16, 16],
    'lambda_in_a_default': [0, 0],
    'lambda_in_a_comprehension': [16, 16],
    'module_lambda': 0,
    'lambda_in_an_annotation': [16, 16, 16, 16],
    'annotation_lambda_is_no_method': False,
    'exec_defs': (0, 0),
    'coroutine_code_matches': [(0, 0), (0, 0), (16, 16), (16, 16)],
    'local_class_method_flags': 134217747,
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
