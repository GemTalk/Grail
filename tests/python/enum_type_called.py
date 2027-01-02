"""enum.EnumType called with a name, bases and a namespace, as types.new_class
and a class statement in Cython call it."""

import enum
import types

r = {}


def t(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__, str(e)


def fill(ns):
    def double(self):
        return self.value * 2

    ns['__module__'] = 'somewhere'
    ns['__qualname__'] = 'Outer.Made'
    ns['A'] = 1
    ns['B'] = 2
    ns['double'] = double
    ns['_private'] = 3
    return ns


def shape(C):
    return (
        C.__name__,
        C.__qualname__,
        C.__module__,
        [(m.name, m.value) for m in C],
        C.B.double(),
        C(2) is C.B,
        C['A'] is C.A,
        C.A == 1,
        type(C) is enum.EnumType,
        C.__mro__[1].__name__,
    )


EnumType = enum.EnumType
for base in (enum.Enum, enum.IntEnum, enum.IntFlag, enum.Flag):
    n = base.__name__
    r['called ' + n] = t(
        lambda: shape(EnumType('Made', (base,), fill(EnumType.__prepare__('Made', (base,)))))
    )
    r['new_class ' + n] = t(lambda: shape(types.new_class('Made', (base,), {}, fill)))


def autos(ns):
    ns['X'] = enum.auto()
    ns['Y'] = enum.auto()


def hooks(ns):
    def __init__(self, n):
        self.twice = n * 2

    def _missing_(cls, value):
        return cls.ONE

    ns['__init__'] = __init__
    ns['_missing_'] = classmethod(_missing_)
    ns['ONE'] = 1


r['namespace'] = type(type(enum.IntEnum).__prepare__('X', (enum.IntEnum,))).__name__
r['auto'] = t(lambda: [m.value for m in types.new_class('Autos', (enum.Enum,), {}, autos)])
r['auto flag'] = t(lambda: [m.value for m in types.new_class('Autos', (enum.Flag,), {}, autos)])
r['auto str'] = t(lambda: [m.value for m in types.new_class('Autos', (enum.StrEnum,), {}, autos)])
r['hooks'] = t(
    lambda: (lambda C: (C.ONE.twice, C(7).name))(types.new_class('H', (enum.Enum,), {}, hooks))
)
r['mixin'] = t(
    lambda: (lambda C: (C.A + 1, isinstance(C.A, int)))(
        types.new_class('M', (int, enum.Enum), {}, fill)
    )
)
r['no members'] = t(lambda: list(types.new_class('Base', (enum.Enum,))))
r['members are final'] = t(
    lambda: types.new_class('Sub', (types.new_class('Made', (enum.Enum,), {}, fill),), {}, fill)
)
r['plain dict'] = t(lambda: EnumType('Made', (enum.Enum,), {}))
r['type() with a plain dict'] = t(lambda: type('Made', (enum.IntEnum,), {'A': 1}))
r['two arguments'] = t(lambda: EnumType('Made', (enum.Enum,)))
r['one argument'] = t(lambda: EnumType('Made'))
r['prepare, one argument'] = t(lambda: EnumType.__prepare__('Made'))

NAMESPACE = {}


class Plain(type):
    def __prepare__(*args):
        return NAMESPACE


r["a metaclass of one's own, __prepare__ a plain function"] = (
    Plain.__prepare__('Made', ()) is NAMESPACE,
    types.prepare_class('Made', (), {'metaclass': Plain})[1] is NAMESPACE,
)
r['type.__prepare__'] = type.__prepare__(), type.__prepare__('Made', (), x=1)


class Body(enum.Enum):
    RED = 1
    _one = 2
    _RED = 1
    __mangled = 3
    _lower = str.lower

    def show(self):
        return self.name, self.value


class Bits(enum.Flag):
    A = 1
    _B = 2


r['class body'] = (
    [m.name for m in Body],
    Body._one.show(),
    Body._RED is Body.RED,
    Body._Body__mangled,
    Body('_ONE'[1:].count('O') + 1).name,
)
r['class body, a method value'] = Body._lower('ABC')
r['class body, a flag'] = [m.name for m in Bits], (Bits.A | Bits._B).name, Bits(2) is Bits._B


def deleted():
    class E(enum.Enum):
        A = 1
        b = classmethod(lambda cls: 1)
        _c = b
        del b, _c

    return [m.name for m in E]


r['class body, deleted names'] = t(deleted)
r['functional'] = t(lambda: [(m.name, m.value) for m in enum.Enum('F', ['a', '_b', 'c'])])

EXPECTED = {
    'called Enum': (
        'Made',
        'Outer.Made',
        'somewhere',
        [('A', 1), ('B', 2), ('_private', 3)],
        4,
        True,
        True,
        False,
        True,
        'Enum',
    ),
    'new_class Enum': (
        'Made',
        'Outer.Made',
        'somewhere',
        [('A', 1), ('B', 2), ('_private', 3)],
        4,
        True,
        True,
        False,
        True,
        'Enum',
    ),
    'called IntEnum': (
        'Made',
        'Outer.Made',
        'somewhere',
        [('A', 1), ('B', 2), ('_private', 3)],
        4,
        True,
        True,
        True,
        True,
        'IntEnum',
    ),
    'new_class IntEnum': (
        'Made',
        'Outer.Made',
        'somewhere',
        [('A', 1), ('B', 2), ('_private', 3)],
        4,
        True,
        True,
        True,
        True,
        'IntEnum',
    ),
    'called IntFlag': (
        'Made',
        'Outer.Made',
        'somewhere',
        [('A', 1), ('B', 2)],
        4,
        True,
        True,
        True,
        True,
        'IntFlag',
    ),
    'new_class IntFlag': (
        'Made',
        'Outer.Made',
        'somewhere',
        [('A', 1), ('B', 2)],
        4,
        True,
        True,
        True,
        True,
        'IntFlag',
    ),
    'called Flag': (
        'Made',
        'Outer.Made',
        'somewhere',
        [('A', 1), ('B', 2)],
        4,
        True,
        True,
        False,
        True,
        'Flag',
    ),
    'new_class Flag': (
        'Made',
        'Outer.Made',
        'somewhere',
        [('A', 1), ('B', 2)],
        4,
        True,
        True,
        False,
        True,
        'Flag',
    ),
    'namespace': 'EnumDict',
    'auto': [1, 2],
    'auto flag': [1, 2],
    'auto str': ['x', 'y'],
    'hooks': (2, 'ONE'),
    'mixin': (2, True),
    'no members': [],
    'members are final': ('TypeError', "<enum 'Sub'> cannot extend <enum 'Made'>"),
    'plain dict': ('AttributeError', "'dict' object has no attribute '_member_names'"),
    'type() with a plain dict': (
        'AttributeError',
        "'dict' object has no attribute '_member_names'",
    ),
    'two arguments': (
        'TypeError',
        "EnumType.__new__() missing 1 required positional argument: 'classdict'",
    ),
    'one argument': (
        'TypeError',
        "EnumType.__new__() missing 2 required positional arguments: 'bases' and 'classdict'",
    ),
    'prepare, one argument': (
        'TypeError',
        "EnumType.__prepare__() missing 1 required positional argument: 'bases'",
    ),
    "a metaclass of one's own, __prepare__ a plain function": (True, True),
    'type.__prepare__': ({}, {}),
    'class body': (['RED', '_one'], ('_one', 2), True, 3, '_one'),
    'class body, a method value': 'abc',
    'class body, a flag': (['A', '_B'], 'A|_B', True),
    'class body, deleted names': ['A'],
    'functional': [('a', 1), ('_b', 2), ('c', 3)],
}


def mismatches():
    return [(k, r[k], EXPECTED.get(k)) for k in r if r[k] != EXPECTED.get(k)]


if __name__ == '__main__':
    for k in r:
        print('OK' if r[k] == EXPECTED.get(k) else 'FAIL', k)
