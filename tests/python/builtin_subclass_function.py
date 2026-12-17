"""A function assigned in a subclass of a built-in is a method, as in any class.

    def describe(self):
        return type(self).__name__

    class Config(dict):
        describe = describe

    Config().describe()     # called describe with no argument

Grail reads a class-body value through an instance of a plain class and through
one of a list, dict, str, int or exception subclass in two places, and only the
first bound a function to the instance.  On those subclasses a function stored
over a @staticmethod or @classmethod was not bound either.

Every expectation was measured against CPython 3.14.
"""

import functools

RESULTS = {}


def check(name, fn, want):
    try:
        got = fn()
    except Exception as e:
        got = type(e).__name__ + ': ' + str(e)[:150]
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def function(self, *args):
    return 'function', type(self).__name__, len(args)


def starred(*args):
    return 'starred', [type(a).__name__ for a in args]


def wrapped(f):
    @functools.wraps(f)
    def wrapper(*args):
        return 'wrapped', f(*args)
    return wrapper


def call(o):
    return o.f(), o.f(1), o.g(), o.h(1)


for base in (object, dict, list, set, tuple, str, int, float, Exception, KeyError):

    class C(base):
        f = function
        g = starred
        h = lambda self, *args: ('lambda', type(self).__name__, len(args))
        size = len
        number = 5

        def call(self):
            return self.f(), self.f(1), self.g(), self.h(1)

    class D(C):
        pass

    for K in (C, D):
        n = K.__name__
        want = (('function', n, 0), ('function', n, 1), ('starred', [n]), ('lambda', n, 1))
        what = 'subclass of ' + base.__name__ + ', ' + n
        check(what, lambda: call(K()), want)
        check(what + ', through self', lambda: K().call(), want)
        check(what + ', read first', lambda: [getattr(K(), a)() for a in 'fgh'],
              [('function', n, 0), ('starred', [n]), ('lambda', n, 0)])
        check(what + ', on the class', lambda: (K.f(K(), 1), K.number, K().number, K.f is function),
              (('function', n, 1), 5, 5, True))

check('a built-in function is not bound', lambda: C.__mro__[0].size([1, 2]), 2)
check('nor is it on a dict', lambda: type('E', (dict,), {'size': len})().size([1, 2]), 2)

for base in (object, dict, list, str, Exception):

    class S(base):
        @staticmethod
        def s(*args):
            return 'S.s', len(args)

        @classmethod
        def c(cls, *args):
            return 'S.c', cls.__name__, len(args)

        @staticmethod
        @wrapped
        def ws(*args):
            return len(args)

        @classmethod
        @wrapped
        def wc(cls, *args):
            return cls.__name__, len(args)

    class T(S):
        s = function
        c = function

        def call(self):
            return self.s(), self.c(1)

    class U(T):
        pass

    what = 'on ' + base.__name__ + ', '
    check(what + 'the class-side defs', lambda: (S().s(1), S().c(1), S().ws(1), S().wc(1)),
          (('S.s', 1), ('S.c', 'S', 1), ('wrapped', 1), ('wrapped', ('S', 1))))
    check(what + 'a function over them', lambda: (U().s(), U().c(1), U().call(), U().ws(1), U().wc(1)),
          (('function', 'U', 0), ('function', 'U', 1), (('function', 'U', 0), ('function', 'U', 1)),
           ('wrapped', 1), ('wrapped', ('U', 1))))

    class V(S):
        pass

    S.s = function
    S.c = staticmethod(starred)
    check(what + 'stored later', lambda: (V().s(), V().s(1), V().c(1), V.c(1), S().s(1)),
          (('function', 'V', 0), ('function', 'V', 1), ('starred', ['int']), ('starred', ['int']),
           ('function', 'S', 1)))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)
