"""``X.__new__(cls)`` with nothing but the class, for a built-in value type X:
an empty cls, never cls converted to an X (#2831).  ``X(cls)`` is the conversion,
and still refuses a class, or for str answers its repr.
"""

import collections
import enum

EMPTY = {set: set(), frozenset: frozenset(), bytes: b'', bytearray: bytearray(),
         float: 0.0, str: '', list: [], dict: {}, tuple: (), int: 0, complex: 0j}


class Meta(type):
    pass


class Mix:
    pass


def value(f, *a):
    try:
        return f(*a)
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


def plain(base):
    class C(base):
        pass
    return C


def shape(obj, cls, base):
    """The exact type, and the built-in's own value."""
    if type(obj) is not cls:
        return 'a ' + type(obj).__name__ + ': ' + repr(obj)
    return base(obj)


def explicit(base):
    C = plain(base)
    return shape(base.__new__(C), C, base)


def itself(base):
    return shape(base.__new__(base), base, base)


def read_from_the_subclass(base):
    C = plain(base)
    return shape(C.__new__(C), C, base)


def starred(base):
    C = plain(base)
    return shape(base.__new__(*(C,)), C, base)


def held(base):
    C = plain(base)
    new = base.__new__
    return shape(new(C), C, base)


def from_the_dict(base):
    C = plain(base)
    return shape(base.__dict__['__new__'](C), C, base)


def mapped(base):
    C = plain(base)
    return shape(list(map(base.__new__, [C]))[0], C, base)


def type_built(base):
    C = type('C', (base,), {})
    return shape(base.__new__(C), C, base)


def calling_super(base):
    class C(base):
        def __new__(cls, *a):
            return super().__new__(cls)
    return shape(C(), C, base)


def calling_super_no_parameters(base):
    class C(base):
        def __new__(cls):
            return super().__new__(cls)
    return shape(C(), C, base)


def calling_the_base(base):
    class C(base):
        def __new__(cls, *a):
            return base.__new__(cls)
    return shape(C(), C, base)


def two_levels(base):
    class B(base):
        def __new__(cls, *a):
            return base.__new__(cls)

    class C(B):
        def __new__(cls, *a):
            return super().__new__(cls, *a)
    return shape(C(), C, base)


def below_a_plain_subclass(base):
    class C(plain(base)):
        def __new__(cls, *a):
            return super().__new__(cls)
    return shape(C(), C, base)


def with_a_metaclass(base):
    class C(base, metaclass=Meta):
        def __new__(cls, *a):
            return super(C, cls).__new__(cls)
    return shape(C(), C, base)


def after_a_mixin(base):
    class C(Mix, base):
        def __new__(cls, *a):
            return super().__new__(cls)
    return shape(C(), C, base)


def same_object(base):
    return base.__new__ is base.__new__ and plain(base).__new__ is base.__new__


def takes_attributes(base):
    C = plain(base)
    o = base.__new__(C)
    o.x = 1
    return o.x


ALLOCATIONS = [explicit, itself, read_from_the_subclass, starred, held,
               from_the_dict, mapped, type_built, calling_super,
               calling_super_no_parameters, calling_the_base, two_levels,
               below_a_plain_subclass, with_a_metaclass]

ROWS = []
for _base, _empty in EMPTY.items():
    _n = _base.__name__
    for _how in ALLOCATIONS:
        ROWS.append((_n + ' ' + _how.__name__, value(_how, _base), _empty))
    if _base is not complex:
        ROWS.append((_n + ' after_a_mixin', value(after_a_mixin, _base), _empty))
    ROWS += [
        (_n + ' same_object', value(same_object, _base), True),
        (_n + ' takes_attributes', value(takes_attributes, _base), 1),
        (_n + ' no class', value(lambda: _base.__new__()),
         'TypeError: ' + _n + '.__new__(): not enough arguments'),
        (_n + ' an int', value(lambda: _base.__new__(5)),
         'TypeError: ' + _n + '.__new__(X): X is not a type object (int)'),
        (_n + ' a str', value(lambda: _base.__new__('ab')),
         'TypeError: ' + _n + '.__new__(X): X is not a type object (str)'),
        (_n + ' an unrelated class', value(lambda: _base.__new__(Mix)),
         'TypeError: ' + _n + '.__new__(Mix): Mix is not a subtype of ' + _n),
        (_n + ' object', value(lambda: _base.__new__(object)),
         'TypeError: ' + _n + '.__new__(object): object is not a subtype of ' + _n),
    ]

# The constructor still converts its argument, so it refuses a class.
for _base in EMPTY:
    if _base is str:
        continue
    _C = plain(_base)
    for _label, _call in (('X(C)', lambda: _base(_C)), ('X(X)', lambda: _base(_base)),
                          ('C(C)', lambda: _C(_C))):
        ROWS.append((_base.__name__ + ' ' + _label,
                     str(value(_call)).partition(':')[0], 'TypeError'))


class Text(str):
    pass



class Colour(enum.Enum):
    RED = 1


class Switch(enum.StrEnum):
    ON = 'on'


class Level(enum.IntEnum):
    LOW = 1


class Named(str, enum.Enum):
    def __new__(cls, v):
        o = str.__new__(cls)
        o._value_ = v
        return o
    X = 'x'


class Raw(bytes, enum.Enum):
    def __new__(cls, v):
        o = bytes.__new__(cls)
        o._value_ = v
        return o
    X = 3


Point = collections.namedtuple('Point', 'x y')

ROWS += [
    ('str of a str subclass', str(Text), "<class '" + __name__ + ".Text'>"),
    ('str of str', str(str), "<class 'str'>"),
    ('a str subclass of a class', (str(Text(int)), type(Text(int)) is Text),
     ("<class 'int'>", True)),
    ('list of an enum', value(lambda: list(Colour) == [Colour.RED]), True),
    ('StrEnum', value(lambda: str.__new__(Switch) == ''), True),
    ('IntEnum', value(lambda: int.__new__(Level) + 0), 0),
    ('str enum', value(lambda: (Named.X.value, str.__len__(Named.X))), ('x', 0)),
    ('bytes enum', value(lambda: (Raw.X.value, len(Raw.X))), (3, 0)),
    ('bytes, bytearray', value(lambda: bytes.__new__(bytearray)),
     'TypeError: bytes.__new__(bytearray): bytearray is not a subtype of bytes'),
    ('bytearray, bytes', value(lambda: bytearray.__new__(bytes)),
     'TypeError: bytearray.__new__(bytes): bytes is not a subtype of bytearray'),
    ('set, frozenset', value(lambda: set.__new__(frozenset)),
     'TypeError: set.__new__(frozenset): frozenset is not a subtype of set'),
    ('dict, OrderedDict', value(lambda: repr(dict.__new__(collections.OrderedDict))),
     'OrderedDict()'),
    ('dict, Counter', value(lambda: repr(dict.__new__(collections.Counter))), 'Counter()'),
    ('tuple, namedtuple', value(lambda: tuple.__new__(Point, (1, 2))), Point(1, 2)),
    ('tuple, namedtuple, nothing', value(lambda: len(tuple.__new__(Point))), 0),
    # With a value.
    ('float itself, 1.5', value(lambda: float.__new__(float, 1.5)), 1.5),
    ('float itself, text', value(lambda: float.__new__(float, '1.5')), 1.5),
    ('tuple itself, text', value(lambda: tuple.__new__(tuple, 'ab')), ('a', 'b')),
    ('tuple, text', value(lambda: tuple.__new__(plain(tuple), 'ab') == ('a', 'b')), True),
    ('tuple, generator', value(lambda: tuple.__new__(tuple, (i for i in 'ab'))), ('a', 'b')),
    ('tuple, dict', value(lambda: tuple.__new__(tuple, {'k': 1})), ('k',)),
    ('tuple, list', value(lambda: tuple.__new__(tuple, [1, 2])), (1, 2)),
]

RESULTS = {}
for _name, _got, _want in ROWS:
    RESULTS[_name] = (_got == _want and type(_got) is type(_want)) or (
        'got: ' + ascii(_got)[:200] + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', name, '' if got is True else got)
