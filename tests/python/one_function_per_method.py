"""A method read off a class is the one function its definer holds.

EXPECTED is CPython 3.14's: run this file under it to check.
"""
import collections.abc
from unittest import mock

r = {}


def says(call, *args):
    try:
        return call(*args)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class A:
    def __init__(self):
        self.a = 1

    def over(self):
        return 'A'


class B:
    def __init__(self):
        self.b = 2

    def f(self):
        return self.b

    def over(self):
        return 'B'

    def args(self, x, y=3, *rest, k=4):
        return (self.b, x, y, rest, k)

    @staticmethod
    def s(x):
        return ('B.s', x)

    @classmethod
    def c(cls):
        return cls.__name__

    @property
    def p(self):
        return self.b


class M(A, B):
    def __init__(self):
        A.__init__(self)
        B.__init__(self)


class N(M):
    pass


class S(B):
    pass


class Three(A, S):
    def __init__(self):
        B.__init__(self)


for cls in (M, N, S, Three):
    name = cls.__name__
    r[name + ' function'] = (cls.f is B.f, cls.f == B.f, cls.args is B.args, cls.f.__qualname__,
                             hash(cls.f) == hash(B.f), cls.__dict__.get('f'))
    r[name + ' staticmethod'] = (cls.s is B.s, cls.s == B.s, cls.s.__qualname__, cls.s(1),
                                 cls().s is B.s, cls().s(2))
    r[name + ' classmethod'] = (cls.c == B.c, cls.c.__func__ is B.c.__func__, cls.c())
    r[name + ' property'] = cls.p is B.p
    r[name + ' bound'] = (cls().f.__func__ is B.f, cls().args.__func__ is B.args)
    r[name + ' calls'] = (cls.f(cls()), B.f(cls()), cls.args(cls(), 1), cls.args(cls(), 1, 2, 5, k=6),
                          cls().f(), says(cls.f))
    r[name + ' over'] = (cls.over is A.over, cls.over is B.over, cls.over(cls()))


class Own(M):
    def f(self):
        return ('Own', super().f())

    @staticmethod
    def s(x):
        return ('Own.s', x)


r['an override'] = (Own.f is B.f, Own.f is Own.f, Own.s is B.s, Own.s is Own.s, Own.s(1), Own().f())

# A store on an instance leaves the class's function alone.
f, args, s, mf = B.f, B.args, B.s, M.f
b, m = B(), M()
b.f = lambda: 'instance'
b.args = lambda *a: 'instance args'
b.s = lambda *a: 'instance s'
m.f = lambda: 'instance m'
r['after a store on an instance'] = (B.f is f, B.args is args, B.s is s, M.f is mf, M.f is B.f,
                                     N.f is B.f, S.f is B.f, S.s is s, B.__dict__['f'] is f)
r['calls after it'] = (b.f(), B.f(b), B().f(), b.args(1), B.args(b, 1), b.s(1), B().s(1), m.f(),
                       M.f(m), B.f(m), M().f(), N().f())
with mock.patch.object(b, 'over', return_value='patched'):
    r['during an instance patch'] = (b.over(), B.over(b), B().over())
r['after an instance patch'] = (b.over(), B.over(b))

# A store on a class is what a read answers, and storing the function back
# restores it.
other = lambda self: 'other'
B.f = other
r['after a store on the class'] = (B.f is other, S.f is other, M.f is other, f(B()), B().f(), M().f(),
                                   S().f(), m.f())
B.f = f
r['after it is put back'] = (B.f is f, S.f is f, M.f is f, B().f(), M().f(), S().f(), m.f())
with mock.patch.object(B, 'args', return_value='patched'):
    r['during a class patch'] = (B().args(1), M().args(1), B.args(1))
r['after a class patch'] = (B.args is args, M.args is args, M().args(1))
with mock.patch.object(B, 's', return_value='patched'):
    r['during a static patch'] = (B.s(1), M.s(1), S.s(1), s(1))
r['after a static patch'] = (B.s is s, M.s is s, S.s is s, S.s(1))


# After a del, a class answers what it now inherits.
class Base:
    def d(self):
        return 'Base.d'

    @staticmethod
    def e():
        return 'Base.e'


class Mid(Base):
    def d(self):
        return 'Mid.d'

    @staticmethod
    def e():
        return 'Mid.e'


class Low(Mid):
    pass


d, e = Low.d, Low.e
r['before a del'] = (d is Mid.d, e is Mid.e, Low.d(Low()), Low.e())
del Mid.d, Mid.e
r['after a del'] = (Low.d is Base.d, Low.e is Base.e, Mid.e is Base.e, Low.d(Low()), Low.e(), d(Low()),
                    e(), Low().d(), Low().e())


class Mapped(collections.abc.Mapping):
    def __getitem__(self, key):
        raise KeyError(key)

    def __len__(self):
        return 0

    def __iter__(self):
        return iter(())


class Mixed(A, Mapped):
    pass


class Numbers(A, dict):
    pass


r['an abstract base'] = (Mapped.get is collections.abc.Mapping.get, Mixed.get is collections.abc.Mapping.get,
                         Mixed.__contains__ is collections.abc.Mapping.__contains__)
r['a built-in second'] = (Numbers.keys is dict.keys, Numbers.get is dict.get,
                          Numbers.__len__ is dict.__len__, Numbers().get(1))

EXPECTED = {
    'M function':
        (True, True, True, 'B.f', True, None),
    'M staticmethod':
        (True, True, 'B.s', ('B.s', 1), True, ('B.s', 2)),
    'M classmethod':
        (False, True, 'M'),
    'M property':
        True,
    'M bound':
        (True, True),
    'M calls':
        (2, 2, (2, 1, 3, (), 4), (2, 1, 2, (5,), 6), 2, "TypeError: B.f() missing 1 required positional argument: 'self'"),
    'M over':
        (True, False, 'A'),
    'N function':
        (True, True, True, 'B.f', True, None),
    'N staticmethod':
        (True, True, 'B.s', ('B.s', 1), True, ('B.s', 2)),
    'N classmethod':
        (False, True, 'N'),
    'N property':
        True,
    'N bound':
        (True, True),
    'N calls':
        (2, 2, (2, 1, 3, (), 4), (2, 1, 2, (5,), 6), 2, "TypeError: B.f() missing 1 required positional argument: 'self'"),
    'N over':
        (True, False, 'A'),
    'S function':
        (True, True, True, 'B.f', True, None),
    'S staticmethod':
        (True, True, 'B.s', ('B.s', 1), True, ('B.s', 2)),
    'S classmethod':
        (False, True, 'S'),
    'S property':
        True,
    'S bound':
        (True, True),
    'S calls':
        (2, 2, (2, 1, 3, (), 4), (2, 1, 2, (5,), 6), 2, "TypeError: B.f() missing 1 required positional argument: 'self'"),
    'S over':
        (False, True, 'B'),
    'Three function':
        (True, True, True, 'B.f', True, None),
    'Three staticmethod':
        (True, True, 'B.s', ('B.s', 1), True, ('B.s', 2)),
    'Three classmethod':
        (False, True, 'Three'),
    'Three property':
        True,
    'Three bound':
        (True, True),
    'Three calls':
        (2, 2, (2, 1, 3, (), 4), (2, 1, 2, (5,), 6), 2, "TypeError: B.f() missing 1 required positional argument: 'self'"),
    'Three over':
        (True, False, 'A'),
    'an override':
        (False, True, False, True, ('Own.s', 1), ('Own', 2)),
    'after a store on an instance':
        (True, True, True, True, True, True, True, True, True),
    'calls after it':
        ('instance', 2, 2, 'instance args', (2, 1, 3, (), 4), 'instance s', ('B.s', 1), 'instance m', 2, 2, 2, 2),
    'during an instance patch':
        ('patched', 'B', 'B'),
    'after an instance patch':
        ('B', 'B'),
    'after a store on the class':
        (True, True, True, 2, 'other', 'other', 'other', 'instance m'),
    'after it is put back':
        (True, True, True, 2, 2, 2, 'instance m'),
    'during a class patch':
        ('patched', 'patched', 'patched'),
    'after a class patch':
        (True, True, (2, 1, 3, (), 4)),
    'during a static patch':
        ('patched', 'patched', 'patched', ('B.s', 1)),
    'after a static patch':
        (True, True, True, ('B.s', 1)),
    'before a del':
        (True, True, 'Mid.d', 'Mid.e'),
    'after a del':
        (True, True, True, 'Base.d', 'Base.e', 'Mid.d', 'Mid.e', 'Base.d', 'Base.e'),
    'an abstract base':
        (True, True, True),
    'a built-in second':
        (True, True, True, None),
}


def mismatches():
    return [(k, r.get(k, 'missing'), EXPECTED.get(k, 'unexpected'))
            for k in {**EXPECTED, **r} if k not in r or k not in EXPECTED or r[k] != EXPECTED[k]]


if __name__ == '__main__':
    bad = {k: (got, want) for k, got, want in mismatches()}
    for name in EXPECTED:
        if name in bad:
            print('FAIL', name, 'got %r, want %r' % bad[name])
        else:
            print('OK  ', name)
