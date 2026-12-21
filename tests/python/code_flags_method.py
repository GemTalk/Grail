"""``CO_METHOD`` in ``co_flags``: set when a function's scope is a class body.

CPython 3.14 sets ``CO_METHOD`` (0x8000000) on the code of every def, lambda
and generator expression whose ENCLOSING SCOPE is a class body -- however it is
nested in statements (``if``, ``for``, ``try``), and for an expression the class
body itself evaluates: a def's defaults and decorators, a class's keywords, a
comprehension's first iterable.  It is not set when a function, a lambda, a
comprehension or an annotation scope lies between (a later iterable, a nested
def, a PEP 695 generic def, an annotation).  Grail never set it (#2876).

Generator expressions are not checked: their code objects are #2822.  Nor is
the whole flag word of a function-local class's method, which also lacks
CO_NESTED (#2909); its CO_METHOD bit is checked alone.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

CO_METHOD = 0x8000000


def flag(f):
    return bool(f.__code__.co_flags & CO_METHOD)


def deco_with(x):
    def d(f):
        f.extra = x
        return f
    return d


class Meta(type):
    def __new__(m, n, b, ns, **kw):
        c = super().__new__(m, n, b, ns)
        c.kw = kw
        return c


class C:
    def m(self, f=lambda: 1):
        return f

    lam = lambda: 1

    @staticmethod
    def s():
        pass

    @classmethod
    def c(cls):
        pass

    async def am(self):
        pass

    def gen(self):
        yield 1

    if True:
        def cond(self):
            pass

    for _i in range(1):
        def loop(self):
            pass

    try:
        def tried(self):
            pass
    finally:
        pass

    with open(__file__) as _fh:
        def within(self):
            pass

    match 1:
        case 1:
            def matched(self):
                pass

    @deco_with(lambda: 2)
    def d(self):
        pass

    first_iter = [f for f in (lambda: 3,)]
    later_iter = [g for _ in range(1) for g in (lambda: 4,)]
    in_elt = [lambda: 5 for _ in range(1)]

    class K(metaclass=Meta, k=lambda: 6):
        pass

    walrus = (wl := lambda: 7)

    def gm[T](self, f=lambda: 8):
        return f

    def outer(self):
        def inner():
            pass
        return inner

    lam_default = lambda f=lambda: 9: f
    nested_lam = lambda: (lambda: 10)

    class Inner:
        def im(self):
            pass


class G[T]:
    def m(self):
        pass

    lam = lambda: 11


def top():
    pass


top_lambda = lambda: 0


def make_local_class():
    class D:
        def m(self):
            pass

        lam = lambda: 1
    return D


def _results():
    D = make_local_class()
    return {
        'method': flag(C.m),
        'lambda': flag(C.lam),
        'staticmethod': flag(C.s),
        'classmethod': flag(C.__dict__['c'].__func__),
        'async_method': flag(C.am),
        'generator_method': flag(C.gen),
        'in_if': flag(C.cond),
        'in_for': flag(C.loop),
        'in_try': flag(C.tried),
        'in_with': flag(C.within),
        'in_match': flag(C.matched),
        'default_lambda': flag(C.m.__defaults__[0]),
        'decorator_lambda': flag(C.d.extra),
        'first_iterable_lambda': flag(C.first_iter[0]),
        'later_iterable_lambda': flag(C.later_iter[0]),
        'element_lambda': flag(C.in_elt[0]),
        'class_keyword_lambda': flag(C.K.kw['k']),
        'walrus_lambda': flag(C.walrus),
        'generic_method': flag(C.gm),
        'generic_method_default': flag(C.gm.__defaults__[0]),
        'nested_def': flag(C().outer()),
        'lambda_default_lambda': flag(C.lam_default.__defaults__[0]),
        'lambda_in_lambda': flag(C.nested_lam()),
        'nested_class_method': flag(C.Inner.im),
        'generic_class_method': flag(G.m),
        'generic_class_lambda': flag(G.lam),
        'module_def': flag(top),
        'module_lambda': flag(top_lambda),
        'local_class_method': flag(D.m),
        'local_class_lambda': flag(D.lam),
        'method_flags': C.m.__code__.co_flags,
        'generator_method_flags': C.gen.__code__.co_flags,
        'async_method_flags': C.am.__code__.co_flags,
        'lambda_flags': C.lam.__code__.co_flags,
    }


EXPECTED = {
    'method': True,
    'lambda': True,
    'staticmethod': True,
    'classmethod': True,
    'async_method': True,
    'generator_method': True,
    'in_if': True,
    'in_for': True,
    'in_try': True,
    'in_with': True,
    'in_match': True,
    'default_lambda': True,
    'decorator_lambda': True,
    'first_iterable_lambda': True,
    'later_iterable_lambda': False,
    'element_lambda': False,
    'class_keyword_lambda': True,
    'walrus_lambda': True,
    'generic_method': False,
    'generic_method_default': True,
    'nested_def': False,
    'lambda_default_lambda': True,
    'lambda_in_lambda': False,
    'nested_class_method': True,
    'generic_class_method': True,
    'generic_class_lambda': True,
    'module_def': False,
    'module_lambda': False,
    'local_class_method': True,
    'local_class_lambda': True,
    'method_flags': 134217731,
    'generator_method_flags': 134217763,
    'async_method_flags': 134217859,
    'lambda_flags': 134217731,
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
