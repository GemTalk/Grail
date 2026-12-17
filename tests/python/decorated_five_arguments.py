"""A decorated method with five parameters or more can be called.

    class A:
        @wrapped
        def m(self, a, b, c, d, e): return 'A.m'

    A().m(1, 2, 3, 4, 5)        # RecursionError

Up to four arguments Grail runs the very method the wrapper holds.  The kernel has
no such call for five, so the method was sent by name when its own class answered
the name.  In a class with a decorated def what answers is the dispatcher that
calls the wrapper, which called the def, which was the dispatcher again (UnboundMethod
>> ___performMethod___:on:args:).

Every expectation was measured against CPython 3.14.
"""

import contextlib
import functools

RESULTS = {}


def check(name, fn, want):
    try:
        got = fn()
    except Exception as e:
        got = type(e).__name__ + ': ' + str(e)[:150]
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def wrapped(f):
    @functools.wraps(f)
    def w(*args, **kwargs):
        return 'w', f(*args, **kwargs)
    return w


class A:
    @wrapped
    def four(self, a, b, c, d):
        return 'four', a, d

    @wrapped
    def five(self, a, b, c, d, e):
        return 'five', a, e

    @wrapped
    def seven(self, a, b, c, d, e, f, g=7):
        return 'seven', a, g

    @wrapped
    @wrapped
    def twice(self, a, b, c, d, e):
        return 'twice', e

    @functools.lru_cache
    def cached(self, a, b, c, d, e):
        return 'cached', e

    @contextlib.contextmanager
    def managed(self, a, b, c, d, e):
        yield 'managed', e

    @classmethod
    @wrapped
    def made(cls, a, b, c, d, e):
        return 'made', cls.__name__, e

    @staticmethod
    @wrapped
    def static(a, b, c, d, e):
        return 'static', e

    @wrapped
    def factorial(self, n, b, c, d, e):
        return 1 if n < 2 else n * self.factorial(n - 1, b, c, d, e)[1]

    def call(self):
        return self.five(1, 2, 3, 4, 5)

    def plain(self, a, b, c, d, e):
        return 'plain', e


class B(A):
    @wrapped
    def five(self, a, b, c, d, e):
        return 'B.five', super().five(a, b, c, d, e)

    @wrapped
    def plain(self, a, b, c, d, e):
        return 'B.plain', super().plain(a, b, c, d, e), A.plain(self, a, b, c, d, e)


class C(A):
    pass


def with_managed():
    with A().managed(1, 2, 3, 4, 5) as got:
        return got


def stored():
    class D:
        def m(self, a, b, c, d, e):
            return 'D.m', e

    original = D.m
    D.m = wrapped(D.m)
    seen = [D().m(1, 2, 3, 4, 5), D.m(D(), 1, 2, 3, 4, 5)]
    D.m = original
    o = D()
    o.m = wrapped(o.m)
    return seen + [D().m(1, 2, 3, 4, 5), o.m(1, 2, 3, 4, 5)]


FIVE = (1, 2, 3, 4, 5)

check('four', lambda: A().four(1, 2, 3, 4), ('w', ('four', 1, 4)))
check('five', lambda: A().five(1, 2, 3, 4, 5), ('w', ('five', 1, 5)))
check('five, unpacked', lambda: A().five(*FIVE), ('w', ('five', 1, 5)))
check('five, one by name', lambda: A().five(1, 2, 3, 4, e=5), ('w', ('five', 1, 5)))
check('five, read first', lambda: (lambda f: f(1, 2, 3, 4, 5))(A().five), ('w', ('five', 1, 5)))
check('five, on the class', lambda: A.five(A(), 1, 2, 3, 4, 5), ('w', ('five', 1, 5)))
check('five, from a method', lambda: A().call(), ('w', ('five', 1, 5)))
check('five, inherited', lambda: (C().five(*FIVE), C().call()), (('w', ('five', 1, 5)),) * 2)
check('five, overridden', lambda: B().five(*FIVE), ('w', ('B.five', ('w', ('five', 1, 5)))))
check('five, over a plain one', lambda: B().plain(*FIVE), ('w', ('B.plain', ('plain', 5), ('plain', 5))))
check('five, __wrapped__', lambda: A.five.__wrapped__(A(), *FIVE), ('five', 1, 5))
check('seven', lambda: (A().seven(1, 2, 3, 4, 5, 6), A().seven(1, 2, 3, 4, 5, 6, 8)),
      (('w', ('seven', 1, 7)), ('w', ('seven', 1, 8))))
check('two decorators', lambda: A().twice(*FIVE), ('w', ('w', ('twice', 5))))
check('lru_cache', lambda: (A().cached(*FIVE), A().cached(*FIVE)), (('cached', 5),) * 2)
check('contextmanager', with_managed, ('managed', 5))
check('classmethod', lambda: (A.made(*FIVE), C().made(*FIVE)), (('w', ('made', 'A', 5)), ('w', ('made', 'C', 5))))
check('staticmethod', lambda: (A.static(*FIVE), A().static(*FIVE)), (('w', ('static', 5)),) * 2)
check('a method that calls itself', lambda: A().factorial(5, 0, 0, 0, 0), ('w', 120))
check('too few', lambda: A().five(1, 2, 3, 4), "TypeError: A.five() missing 1 required positional argument: 'e'")
check('too many', lambda: A().five(1, 2, 3, 4, 5, 6), 'TypeError: A.five() takes 6 positional arguments but 7 were given')
check('a wrapper stored later', stored,
      [('w', ('D.m', 5)), ('w', ('D.m', 5)), ('D.m', 5), ('w', ('D.m', 5))])


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)
