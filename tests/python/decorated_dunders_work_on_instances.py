"""A dunder written as a @classmethod or @staticmethod works on instances.

CPython looks an implicit dunder up on the object's type and binds what it
finds before calling it, so ``@classmethod def __call__(cls, x)'' makes the
class's instances callable -- pyasn1's encoder and decoder are written that
way.  Grail compiles both decorators onto the class side, and an instance was
``not callable'', ``+'' was an unsupported operand and ``[...][obj]'' not an
index, because each asks whether the INSTANCE answers the selector and only a
name some base already defined was forwarded there.

EXPECTED is CPython 3.14.10's answer for each (``--emit'').
"""

import functools
import sys

r = {}


def err(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class Encoder:
    @classmethod
    def __call__(cls, value, spec=None, **options):
        return cls.__name__, value, spec, sorted(options)


class SubEncoder(Encoder):
    pass


class StaticCall:
    @staticmethod
    def __call__(a, b=2):
        return a, b


class NoArgs:
    @classmethod
    def __call__(cls):
        return cls.__name__


ENC = Encoder()
r['call'] = [ENC(1), ENC(1, 2), ENC(1, spec=3, z=4), ENC(*[5], **{'k': 6}),
             SubEncoder()(1), StaticCall()(1), StaticCall()(1, b=5), NoArgs()()]
r['callable'] = [callable(c()) for c in (Encoder, SubEncoder, StaticCall, NoArgs)]
r['call_indirectly'] = [
    list(map(StaticCall(), [1, 2])), sorted([3, 1], key=StaticCall()),
    functools.partial(ENC, 7)(), ENC.__call__(8), Encoder.__call__(9),
    ENC.__call__.__self__ is Encoder, type(Encoder.__dict__['__call__']).__name__]
class StaticPlain:
    @staticmethod
    def __call__(a):
        return 'plain', a


r['call_without_a_keyword_form'] = [
    StaticPlain()(a=1), err(lambda: StaticPlain()()), err(lambda: StaticPlain()(1, 2))]
r['call_arity'] = [err(lambda: NoArgs()(1)), err(lambda: StaticCall()()),
                   err(lambda: StaticCall()(1, 2, 3))]


class Ordinary:
    def __call__(self, a, b):
        return 'Ordinary', a, b


class Decorated:
    @classmethod
    def __call__(cls, a, b):
        return 'Decorated', cls.__name__, a, b


class ClassOverOrdinary(Ordinary):
    @classmethod
    def __call__(cls, a):
        return 'over', cls.__name__, a


class OrdinaryOverDecorated(Decorated):
    def __call__(self, a):
        return 'over', a


class StaticOverDecorated(Decorated):
    @staticmethod
    def __call__(a):
        return 'over', a


class NarrowOrdinary(Ordinary):
    def __call__(self):
        return 'narrow'


r['override'] = [err(lambda: c()(1)) for c in (
    ClassOverOrdinary, OrdinaryOverDecorated, StaticOverDecorated)]
r['override_with_the_bases_count'] = [err(lambda: c()(1, 2)) for c in (
    ClassOverOrdinary, OrdinaryOverDecorated, NarrowOrdinary)]


class Mixin:
    def other(self):
        return 1


class Secondary(Mixin, Decorated):
    pass


class SecondaryStatic(Mixin, StaticPlain):
    pass


class DecoratedFirst(Decorated, Ordinary):
    pass


class OrdinaryFirst(Ordinary, Decorated):
    pass


r['multiple_inheritance'] = [c()(1, 2) for c in (Secondary, DecoratedFirst, OrdinaryFirst)] + [
    Secondary.__call__(1, 2), DecoratedFirst.__call__(1, 2), SecondaryStatic()(1),
    SecondaryStatic()(a=1)]


class SuperFromClass(Decorated):
    @classmethod
    def __call__(cls, a):
        return super().__call__(a, a)


class SuperFromInstance(Decorated):
    def __call__(self, a):
        return super().__call__(a, a)


class Root:
    def m(self, a):
        return 'Root', a


class Middle(Root):
    @classmethod
    def m(cls, a):
        return 'Middle', cls.__name__, a


class Leaf(Middle):
    @classmethod
    def m(cls, a):
        return super().m(a)


r['super'] = [SuperFromClass()(1), SuperFromClass.__call__(1), SuperFromInstance()(1),
              Leaf.m(1), Leaf().m(1)]


class Operators:
    @classmethod
    def __add__(cls, o):
        return cls.__name__, 'add', o

    @staticmethod
    def __radd__(o):
        return 'radd', o

    @staticmethod
    def __iadd__(o):
        return 'iadd', o

    @classmethod
    def __matmul__(cls, o):
        return 'matmul', o

    @staticmethod
    def __neg__():
        return 'neg'

    @classmethod
    def __lt__(cls, o):
        return 'lt', o

    @classmethod
    def __index__(cls):
        return 2

    @staticmethod
    def __int__():
        return 9

    @staticmethod
    def __float__():
        return 1.5

    @staticmethod
    def __round__(n=None):
        return 'round', n

    @classmethod
    def __len__(cls):
        return 4


def inplace():
    x = Operators()
    x += 3
    return x


OP = Operators()
r['operators'] = [OP + 1, 1 + OP, inplace(), OP @ 1, -OP, OP < 1, 'abc'[OP], int(OP),
                  float(OP), round(OP), round(OP, 2), len(OP)]


class ClassLevel:
    """Hooks about the class itself stay off its instances."""

    @classmethod
    def __class_getitem__(cls, k):
        return cls.__name__, k

    @classmethod
    def __init_subclass__(cls, **kw):
        cls.kw = kw


class ClassLevelChild(ClassLevel, z=1):
    pass


r['class_level_hooks'] = [ClassLevel[1], ClassLevelChild.kw, err(lambda: ClassLevel()[1])]


class Stored:
    pass


before = callable(Stored())
Stored.__call__ = lambda self, x: ('stored', x)
r['stored_afterwards'] = [before, callable(Stored()), Stored()(1)]

Decorated.__call__ = lambda self, *a: ('replaced', a)
StaticCall.__call__ = lambda self, *a, **k: ('replaced', a, k)
r['replaced_afterwards'] = [Decorated()(1, 2), StaticCall()(1), StaticCall()(1, b=2)]

EXPECTED = {
    'call':
        [('Encoder', 1, None, []),
         ('Encoder', 1, 2, []),
         ('Encoder', 1, 3, ['z']),
         ('Encoder', 5, None, ['k']),
         ('SubEncoder', 1, None, []),
         (1, 2),
         (1, 5),
         'NoArgs'],
    'callable':
        [True, True, True, True],
    'call_indirectly':
        [[(1, 2), (2, 2)],
         [1, 3],
         ('Encoder', 7, None, []),
         ('Encoder', 8, None, []),
         ('Encoder', 9, None, []),
         True,
         'classmethod'],
    'call_without_a_keyword_form':
        [('plain', 1),
         "TypeError: StaticPlain.__call__() missing 1 required positional argument: 'a'",
         'TypeError: StaticPlain.__call__() takes 1 positional argument but 2 were given'],
    'call_arity':
        ['TypeError: NoArgs.__call__() takes 1 positional argument but 2 were given',
         "TypeError: StaticCall.__call__() missing 1 required positional argument: 'a'",
         'TypeError: StaticCall.__call__() takes from 1 to 2 positional arguments but 3 were '
         'given'],
    'override':
        [('over', 'ClassOverOrdinary', 1), ('over', 1), ('over', 1)],
    'override_with_the_bases_count':
        ['TypeError: ClassOverOrdinary.__call__() takes 2 positional arguments but 3 were given',
         'TypeError: OrdinaryOverDecorated.__call__() takes 2 positional arguments but 3 were '
         'given',
         'TypeError: NarrowOrdinary.__call__() takes 1 positional argument but 3 were given'],
    'multiple_inheritance':
        [('Decorated', 'Secondary', 1, 2),
         ('Decorated', 'DecoratedFirst', 1, 2),
         ('Ordinary', 1, 2),
         ('Decorated', 'Secondary', 1, 2),
         ('Decorated', 'DecoratedFirst', 1, 2),
         ('plain', 1),
         ('plain', 1)],
    'super':
        [('Decorated', 'SuperFromClass', 1, 1),
         ('Decorated', 'SuperFromClass', 1, 1),
         ('Decorated', 'SuperFromInstance', 1, 1),
         ('Middle', 'Leaf', 1),
         ('Middle', 'Leaf', 1)],
    'operators':
        [('Operators', 'add', 1),
         ('radd', 1),
         ('iadd', 3),
         ('matmul', 1),
         'neg',
         ('lt', 1),
         'c',
         9,
         1.5,
         ('round', None),
         ('round', 2),
         4],
    'class_level_hooks':
        [('ClassLevel', 1), {'z': 1}, "TypeError: 'ClassLevel' object is not subscriptable"],
    'stored_afterwards':
        [False, True, ('stored', 1)],
    'replaced_afterwards':
        [('replaced', (1, 2)), ('replaced', (1,), {}), ('replaced', (1,), {'b': 2})],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    if '--emit' in sys.argv:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for key in EXPECTED:
            actual = r.get(key, '<missing>')
            print('%-5s %-32s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
        print(SUMMARY)
