# Regression fixture: vars() of a function is its __dict__ (#3618).
#
# Grail listed the fields of the Smalltalk object behind the function: the
# selectors of a module-level def, and for a nested def or a lambda the block's
# kernel fields and none of its attributes.  (A builtin has no __dict__: #3623.)
#
#     python3.14 tests/python/vars_of_a_function.py

import functools


def plain():
    pass


plain.x = 1


def _nested():
    def g():
        pass
    g.x = 1
    return g


def _bare():
    def g():
        pass
    return g


nested = _nested()
lam = lambda: 1
lam.y = 2


class C:
    def m(self):
        pass
    m.z = 3

    @classmethod
    def c(cls):
        pass

    @staticmethod
    def s():
        pass


@functools.wraps(plain)
def wrapper():
    pass


def _update():
    f = _bare()
    vars(f).update(a=1, b=2)
    return f.a, f.b, sorted(vars(f))


def _update_module_level():
    vars(plain)['added'] = 5
    try:
        return plain.added
    finally:
        del plain.added


CHECKS = {
    'a module-level def': (lambda: vars(plain), {'x': 1}),
    'a nested def': (lambda: vars(nested), {'x': 1}),
    'a nested def with no attribute': (lambda: vars(_bare()), {}),
    'a lambda': (lambda: vars(lam), {'y': 2}),
    'a method read from the class': (lambda: vars(C.m), {'z': 3}),
    'a bound method': (lambda: vars(C().m), {'z': 3}),
    'a classmethod': (lambda: vars(C.c), {}),
    'a staticmethod': (lambda: vars(C.s), {}),
    'a functools.wraps wrapper': (
        lambda: (vars(wrapper)['x'], vars(wrapper)['__wrapped__'] is plain), (1, True)),
    'the same mapping as __dict__': (
        lambda: [vars(f) == f.__dict__ for f in (plain, nested, lam, C.m)], [True] * 4),
    'a store through it, nested': (_update, (1, 2, ['a', 'b'])),
    'a store through it, module level': (_update_module_level, 5),
}


def _value(check):
    try:
        return check()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


RESULTS = {}
for _name, (_check, _want) in CHECKS.items():
    _got = _value(_check)
    RESULTS[_name] = (_got == _want) or ('got: ' + ascii(_got)[:200] + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', name, '' if got is True else got)
