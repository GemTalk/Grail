"""Members of an enum with a data type, as CPython makes them (#3913, #3922).

CPython's EnumType builds a member with the data type's __new__ and then finds
its value: what __new__ stored in _value_, or else the data type called with the
same arguments.  The member IS the data type's object, so its number, its bytes
or its items come from __new__ and not from _value_.

Run it under CPython to check the expected values.
"""
import enum
from datetime import date, timedelta
from enum import Enum, Flag, IntEnum, StrEnum

r = {}


def show(f):
    try:
        return repr(f())
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


def explicit(t, v):
    class E(t, Enum):
        def __new__(cls, *x):
            o = t.__new__(cls, *x)
            o._value_ = x[0]
            return o
        ONE = v
    return E


def through_super(t, v):
    class E(t, Enum):
        def __new__(cls, *x):
            o = super().__new__(cls, *x)
            o._value_ = x
            return o
        ONE = v
    return E


def plain(t, v):
    class E(t, Enum):
        ONE = v
    return E


TYPES = [(int, 1), (float, 1.5), (str, 'a'), (bytes, b'a'), (complex, 1j),
         (tuple, (1, 2)), (tuple, ((1, 2),)), (frozenset, 'a'), (list, 'ab'),
         (date, (2026, 1, 2)), (timedelta, 3)]

for t, v in TYPES:
    for make in (plain, explicit, through_super):
        r['%s %s %r' % (make.__name__, t.__name__, v)] = (
            show(lambda: make(t, v).ONE), show(lambda: make(t, v).ONE.value),
            show(lambda: isinstance(make(t, v).ONE, t)))


class Shifted(int, Enum):
    def __new__(cls, x):
        o = int.__new__(cls, x)
        o._value_ = x + 100
        return o
    ONE = 1
    TWO = 2


r['number and value'] = (int(Shifted.ONE), Shifted.ONE + 1, Shifted.ONE.value,
                         Shifted.ONE == 1, Shifted.ONE == 101, hash(Shifted.ONE) == hash(1),
                         Shifted(101) is Shifted.ONE, Shifted.ONE < Shifted.TWO,
                         [10, 20, 30][Shifted.ONE], repr(Shifted.TWO),
                         '%d' % Shifted.ONE, Shifted.ONE | 2, -Shifted.ONE)


class Padded(str, Enum):
    def __new__(cls, x):
        o = str.__new__(cls, x * 2)
        o._value_ = x
        return o
    A = 'ab'


r['text and value'] = (str.__str__(Padded.A), Padded.A + '!', Padded.A.value,
                       Padded.A == 'abab', Padded.A == 'ab', len(Padded.A),
                       Padded('ab') is Padded.A, Padded.A.upper())


class Half(float, Enum):
    def __new__(cls, x):
        o = float.__new__(cls, x / 2)
        o._value_ = x
        return o
    A = 3


r['float and value'] = (float(Half.A), Half.A + 1, Half.A.value, Half.A == 1.5,
                        Half(3) is Half.A)


def refused(*bases):
    class E(*bases):
        def __new__(cls, *x):
            o = super().__new__(cls, *x)
            o._value_ = x[0]
            return o
        ONE = 1
    return E


class Mixin:
    def hello(self):
        return 'hello'


class MyInt(int):
    def __new__(cls, *a):
        return super().__new__(cls, *a)


r['super in a plain enum'] = show(lambda: refused(Enum).ONE)
r['super in an IntEnum'] = show(lambda: refused(IntEnum).ONE)
r['super in a StrEnum'] = show(lambda: refused(StrEnum).ONE)
r['super in a Flag'] = show(lambda: refused(Flag).ONE)
r['super after a mixin'] = show(lambda: refused(Mixin, Enum).ONE)
r['super with a mixin and int'] = show(lambda: refused(Mixin, int, Enum).ONE)
r['super with a subclass of int'] = show(lambda: refused(MyInt, Enum).ONE + 1)
r['super with int and a flag'] = show(lambda: refused(int, Flag).ONE)


class Named(bytes, Enum):
    def __new__(cls, value, label):
        o = bytes.__new__(cls, [value])
        o._value_ = value
        o.label = label
        return o
    MERCURY = (1, 'one')
    VENUS = (2, 'two')


r['a documented recipe'] = (Named.VENUS.label, Named.VENUS.value, bytes(Named.VENUS),
                            Named(2) is Named.VENUS, Named.VENUS[0], len(Named.VENUS))

EXPECTED = {
    'plain int 1':
        ('<E.ONE: 1>', '1', 'True'),
    'explicit int 1':
        ('<E.ONE: 1>', '1', 'True'),
    'through_super int 1':
        ("TypeError: descriptor '__repr__' requires a 'int' object but received a 'tuple'", '(1,)', 'True'),
    'plain float 1.5':
        ('<E.ONE: 1.5>', '1.5', 'True'),
    'explicit float 1.5':
        ('<E.ONE: 1.5>', '1.5', 'True'),
    'through_super float 1.5':
        ("TypeError: descriptor '__repr__' requires a 'float' object but received a 'tuple'", '(1.5,)', 'True'),
    "plain str 'a'":
        ("<E.ONE: 'a'>", "'a'", 'True'),
    "explicit str 'a'":
        ("<E.ONE: 'a'>", "'a'", 'True'),
    "through_super str 'a'":
        ("TypeError: descriptor '__repr__' requires a 'str' object but received a 'tuple'", "('a',)", 'True'),
    "plain bytes b'a'":
        ("<E.ONE: b'a'>", "b'a'", 'True'),
    "explicit bytes b'a'":
        ("<E.ONE: b'a'>", "b'a'", 'True'),
    "through_super bytes b'a'":
        ("TypeError: descriptor '__repr__' requires a 'bytes' object but received a 'tuple'", "(b'a',)", 'True'),
    'plain complex 1j':
        ('<E.ONE: 1j>', '1j', 'True'),
    'explicit complex 1j':
        ('<E.ONE: 1j>', '1j', 'True'),
    'through_super complex 1j':
        ("TypeError: descriptor '__repr__' requires a 'complex' object but received a 'tuple'", '(1j,)', 'True'),
    'plain tuple (1, 2)':
        ('<E.ONE: (1, 2)>', '(1, 2)', 'True'),
    'explicit tuple (1, 2)':
        ('<E.ONE: (1, 2)>', '(1, 2)', 'True'),
    'through_super tuple (1, 2)':
        ('<E.ONE: ((1, 2),)>', '((1, 2),)', 'True'),
    'plain tuple ((1, 2),)':
        ('<E.ONE: ((1, 2),)>', '((1, 2),)', 'True'),
    'explicit tuple ((1, 2),)':
        ('<E.ONE: ((1, 2),)>', '((1, 2),)', 'True'),
    'through_super tuple ((1, 2),)':
        ('<E.ONE: (((1, 2),),)>', '(((1, 2),),)', 'True'),
    "plain frozenset 'a'":
        ("<E.ONE: frozenset({'a'})>", "frozenset({'a'})", 'True'),
    "explicit frozenset 'a'":
        ("TypeError: descriptor '__repr__' requires a 'frozenset' object but received a 'str'", "'a'", 'True'),
    "through_super frozenset 'a'":
        ("TypeError: descriptor '__repr__' requires a 'frozenset' object but received a 'tuple'", "('a',)", 'True'),
    "plain list 'ab'":
        ("<E.ONE: ['a', 'b']>", "['a', 'b']", 'True'),
    "explicit list 'ab'":
        ("TypeError: descriptor '__repr__' requires a 'list' object but received a 'str'", "'ab'", 'True'),
    "through_super list 'ab'":
        ("TypeError: descriptor '__repr__' requires a 'list' object but received a 'tuple'", "('ab',)", 'True'),
    'plain date (2026, 1, 2)':
        ('<E.ONE: datetime.date(2026, 1, 2)>', 'datetime.date(2026, 1, 2)', 'True'),
    'explicit date (2026, 1, 2)':
        ("TypeError: descriptor '__repr__' requires a 'datetime.date' object but received a 'int'", '2026', 'True'),
    'through_super date (2026, 1, 2)':
        ("TypeError: descriptor '__repr__' requires a 'datetime.date' object but received a 'tuple'", '(2026, 1, 2)', 'True'),
    'plain timedelta 3':
        ('<E.ONE: datetime.timedelta(days=3)>', 'datetime.timedelta(days=3)', 'True'),
    'explicit timedelta 3':
        ("TypeError: descriptor '__repr__' requires a 'datetime.timedelta' object but received a 'int'", '3', 'True'),
    'through_super timedelta 3':
        ("TypeError: descriptor '__repr__' requires a 'datetime.timedelta' object but received a 'tuple'", '(3,)', 'True'),
    'number and value':
        (1, 2, 101, True, False, True, True, True, 20, '<Shifted.TWO: 102>', '1', 3, -1),
    'text and value':
        ('abab', 'abab!', 'ab', True, False, 4, True, 'ABAB'),
    'float and value':
        (1.5, 2.5, 3, True, True),
    'super in a plain enum':
        'TypeError: do not use `super().__new__; call the appropriate __new__ directly',
    'super in an IntEnum':
        'TypeError: do not use `super().__new__; call the appropriate __new__ directly',
    'super in a StrEnum':
        'TypeError: do not use `super().__new__; call the appropriate __new__ directly',
    'super in a Flag':
        'TypeError: do not use `super().__new__; call the appropriate __new__ directly',
    'super after a mixin':
        'TypeError: do not use `super().__new__; call the appropriate __new__ directly',
    'super with a mixin and int':
        '<E.ONE: 1>',
    'super with a subclass of int':
        '2',
    'super with int and a flag':
        '<E.ONE: 1>',
    'a documented recipe':
        ('two', 2, b'\x02', True, 2, 1),
}


def mismatches():
    return ['%s: %r, expected %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v] + [
            'unexpected row ' + k for k in r if k not in EXPECTED]


if __name__ == '__main__':
    bad = mismatches()
    for k in EXPECTED:
        print('FAIL' if any(b.startswith(k + ':') for b in bad) else 'OK  ', k)
    for b in bad:
        print(b)
