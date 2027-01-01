"""What super(C, C).m and a module's own dunders are bound to (#4025, #4029).

With a class as its second argument super() finds a plain function and binds
nothing to it.  And reading m.__repr__ off a module does not run it.  Every
check is compared with CPython 3.14.  Run as a script, prints one OK or FAIL
line per check.
"""
import json
import types


class A:
    c = 5

    def m(self, x=0):
        return 'A.m', type(self).__name__, x

    def two(self, a, b, *rest, k=None):
        return a, b, rest, k

    lam = lambda self: ('lam', type(self).__name__)

    @classmethod
    def k(cls, x=1):
        return cls.__name__, x

    @staticmethod
    def s(x):
        return x

    @property
    def p(self):
        return 'A.p'

    def __repr__(self):
        return 'an A'


class B(A):
    def m(self, x=0):
        return 'B.m'

    p = 1
    k = s = lam = c = None

    @classmethod
    def made(cls):
        return super().k(7), super().s(8), super().c, super().m(cls(), 9)

    def __init_subclass__(cls, **kw):
        cls.told = kw
        super().__init_subclass__()

    def __new__(cls, *args):
        return super().__new__(cls)


class Mixin:
    def m(self, x=0):
        return 'Mixin.m', super(Mixin, type(self)).m(self, x)


class C(Mixin, B, told=1):
    pass


class D(dict):
    def __len__(self):
        return 99

    @classmethod
    def build(cls):
        return super().fromkeys('ab', 1)


def attempt(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__, str(e)


def methods():
    b, sup = B(), super(B, B)
    return [sup.m(b), sup.m(b, 4), sup.m(b, x=5), sup.m is A.m, type(sup.m).__name__,
            sup.two(b, 1, 2, 3, k=4), sup.lam(b), attempt(sup.m), sup.__repr__(b),
            super(B, b).m(6), super(A, B).__eq__(b, b), super(A, B).__hash__(b) == hash(b),
            super(A, b).__eq__(b)]


def others():
    sup = super(B, B)
    return [sup.k(), sup.k(3), sup.s(4), sup.c, sup.p is A.__dict__['p'], sup.p.fget(B()),
            super(B, B()).p, B.made(), C.made(), C.told, type(B()).__name__]


def of_a_subclass():
    return [super(B, C).m(C()), super(B, C).k(), C().m(2), super(Mixin, C).m(C())]


def assigned():
    class X(A):
        def m(self):
            return 'X'

    class Y(X):
        pass
    out = [super(Y, Y).m(Y())]
    X.m = lambda self: ('assigned', type(self).__name__)
    out += [super(Y, Y).m(Y()), super(Y, Y()).m()]
    del X.m
    return out + [super(Y, Y).m(Y()), super(Y, Y()).m()]


def built_in_base():
    d = D(a=1)
    return [super(D, D).__len__(d), len(d), D.build(), super(D, D).get(d, 'a'),
            super(D, d).__len__(), type(super(D, D).fromkeys('x')).__name__]


def metaclass():
    class Meta(type):
        def __call__(cls, *args):
            return 'called', super().__call__(*args)

        def describe(cls):
            return cls.__name__

    class Sub(Meta):
        def describe(cls):
            return 'Sub', super().describe(), super(Sub, type(cls)).describe(cls)

    class T(metaclass=Sub):
        def __repr__(self):
            return 'a T'
    return [T.describe(), repr(T())]


def of_modules():
    m = types.ModuleType('m', 'doc')
    out = [m.__repr__(), m.__str__(), sorted(m.__dir__()) == sorted(m.__dict__), m.__hash__() == hash(m),
           m.__sizeof__() > 0, callable(m.__repr__), m.__repr__.__name__, '__repr__' in vars(m)]
    f = m.__repr__
    m.__name__ = 'renamed'
    out += [f(), m.__doc__, m.__name__, m.__class__ is types.ModuleType, m.__eq__(m)]
    out += [json.__repr__() == repr(json), json.__hash__() == hash(json),
            'loads' in json.__dir__(), json.__str__() == str(json)]
    m.__dir__ = lambda: ['z']
    m.__repr__ = lambda: 'own'
    return out + [dir(m), m.__dir__(), m.__repr__(), repr(m)]


RESULTS = {
    'methods': [('A.m', 'B', 0), ('A.m', 'B', 4), ('A.m', 'B', 5), True, 'function', (1, 2, (3,), 4),
               ('lam', 'B'), ('TypeError', "A.m() missing 1 required positional argument: 'self'"),
               'an A', ('A.m', 'B', 6), True, True, True],
    'others': [('B', 1), ('B', 3), 4, 5, True, 'A.p', 'A.p', (('B', 7), 8, 5, ('A.m', 'B', 9)),
              (('C', 7), 8, 5, ('A.m', 'C', 9)), {'told': 1}, 'B'],
    'of_a_subclass': [('A.m', 'C', 0), ('C', 1), ('Mixin.m', 'B.m'), 'B.m'],
    'assigned': ['X', ('assigned', 'Y'), ('assigned', 'Y'), ('A.m', 'Y', 0), ('A.m', 'Y', 0)],
    'built_in_base': [1, 99, {'a': 1, 'b': 1}, 1, 1, 'D'],
    'metaclass': [('Sub', 'T', 'T'), "('called', a T)"],
    'of_modules': ["<module 'm'>", "<module 'm'>", True, True, True, True, '__repr__', False,
                  "<module 'renamed'>", 'doc', 'renamed', True, True, True, True, True, True, ['z'],
                  ['z'], 'own', "<module 'renamed'>"],
}


def actual():
    return {f.__name__: f() for f in (
        methods, others, of_a_subclass, assigned, built_in_base, metaclass, of_modules)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))
