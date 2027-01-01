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


def described(member, t):
    # CPython's repr() of a member raises TypeError when its value is not of the type
    return member if isinstance(member.value, t) else member.name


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
            show(lambda: described(make(t, v).ONE, t)), show(lambda: make(t, v).ONE.value),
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


def contents(t, *v):
    class E(t, Enum):
        A = v[0]
        B = v[1]
    return E


L = contents(list, 'ab', [1, 2])
r['a list member'] = (list(L.A), L.A[0], len(L.B), L.A == ['a', 'b'], L.B + [3],
                      L(['a', 'b']) is L.A, L.B.value is L.B, sorted(L.B))
F = contents(frozenset, 'ab', {1, 2})
r['a frozenset member'] = (sorted(F.A), 1 in F.B, F.B & {1}, len(F.A), F.B == {1, 2},
                           F(frozenset('ab')) is F.A, F.B <= {1, 2, 3})
S = contents(set, 'ab', {1, 2})
r['a set member'] = (sorted(S.A), 1 in S.B, S.B | {3}, S.B == {1, 2}, S({1, 2}) is S.B)
D = contents(dict, {'a': 1}, [('b', 2), ('c', 3)])
r['a dict member'] = (D.A['a'], dict(D.B), D.B.value, len(D.B), D.A == {'a': 1}, list(D.B))
C = contents(complex, 1j, (1, 2))
r['a complex member'] = (C.A.imag, C.B.real, C.B.value, C.A + 1, C.A == 1j, abs(C.A),
                         C(1 + 2j) is C.B)
T = contents(tuple, (1, 2), 'ab')


class Pair(tuple):
    pass


class Pairs(Pair, Enum):
    A = 'ab'


class Triples(Pair, Enum):
    def __new__(cls, *items):
        o = tuple.__new__(cls, items)
        o._value_ = len(items)
        return o
    A = 1, 2, 3


r['a tuple subclass member'] = (repr(Pairs.A), tuple(Pairs.A), type(Pairs.A.value).__name__,
                                tuple(Triples.A), Triples.A.value, Triples(3) is Triples.A, Pairs._member_type_.__name__)


class Encoded(str, Enum):
    A = b'x', 'ascii'


class Based(int, Enum):
    A = '11', 2


r['called with several arguments'] = [show(f) for f in (
    lambda: C(1, 2), lambda: T(1, 2), lambda: Encoded(b'x', 'ascii'), lambda: Based('11', 2),
    lambda: Named(1, 2), lambda: L('a', 'b'), lambda: Based(3))]
r['a tuple member'] = (T.A[1], len(T.B), T.B.value, T.A + (3,), T.A == (1, 2), T((1, 2)) is T.A)


class Own(list, Enum):
    def __init__(self, *a):
        self.got = a
    A = 'ab'


r['a list with an __init__'] = (Own.A.got, list(Own.A), show(lambda: Own.A.value))
r['a list of two arguments'] = show(lambda: contents(list, (1, 2), 3))

EXPECTED = {
    'called with several arguments':
        ['ValueError: (1, 2) is not a valid contents.<locals>.E', '<E.A: (1, 2)>', "ValueError: (b'x', 'ascii') is not a valid Encoded", "ValueError: ('11', 2) is not a valid Based", 'ValueError: (1, 2) is not a valid Named', "ValueError: ('a', 'b') is not a valid contents.<locals>.E", '<Based.A: 3>'],
    'a tuple subclass member':
        ("<Pairs.A: ('a', 'b')>", ('a', 'b'), 'Pair', (1, 2, 3), 3, True, 'Pair'),
    'plain int 1':
        ('<E.ONE: 1>', '1', 'True'),
    'explicit int 1':
        ('<E.ONE: 1>', '1', 'True'),
    'through_super int 1':
        ("'ONE'", '(1,)', 'True'),
    'plain float 1.5':
        ('<E.ONE: 1.5>', '1.5', 'True'),
    'explicit float 1.5':
        ('<E.ONE: 1.5>', '1.5', 'True'),
    'through_super float 1.5':
        ("'ONE'", '(1.5,)', 'True'),
    "plain str 'a'":
        ("<E.ONE: 'a'>", "'a'", 'True'),
    "explicit str 'a'":
        ("<E.ONE: 'a'>", "'a'", 'True'),
    "through_super str 'a'":
        ("'ONE'", "('a',)", 'True'),
    "plain bytes b'a'":
        ("<E.ONE: b'a'>", "b'a'", 'True'),
    "explicit bytes b'a'":
        ("<E.ONE: b'a'>", "b'a'", 'True'),
    "through_super bytes b'a'":
        ("'ONE'", "(b'a',)", 'True'),
    'plain complex 1j':
        ('<E.ONE: 1j>', '1j', 'True'),
    'explicit complex 1j':
        ('<E.ONE: 1j>', '1j', 'True'),
    'through_super complex 1j':
        ("'ONE'", '(1j,)', 'True'),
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
        ("'ONE'", "'a'", 'True'),
    "through_super frozenset 'a'":
        ("'ONE'", "('a',)", 'True'),
    "plain list 'ab'":
        ("<E.ONE: ['a', 'b']>", "['a', 'b']", 'True'),
    "explicit list 'ab'":
        ("'ONE'", "'ab'", 'True'),
    "through_super list 'ab'":
        ("'ONE'", "('ab',)", 'True'),
    'plain date (2026, 1, 2)':
        ('<E.ONE: datetime.date(2026, 1, 2)>', 'datetime.date(2026, 1, 2)', 'True'),
    'explicit date (2026, 1, 2)':
        ("'ONE'", '2026', 'True'),
    'through_super date (2026, 1, 2)':
        ("'ONE'", '(2026, 1, 2)', 'True'),
    'plain timedelta 3':
        ('<E.ONE: datetime.timedelta(days=3)>', 'datetime.timedelta(days=3)', 'True'),
    'explicit timedelta 3':
        ("'ONE'", '3', 'True'),
    'through_super timedelta 3':
        ("'ONE'", '(3,)', 'True'),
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
    'a list member':
        (['a', 'b'], 'a', 2, True, [1, 2, 3], True, False, [1, 2]),
    'a frozenset member':
        (['a', 'b'], True, frozenset({1}), 2, True, True, True),
    'a set member':
        (['a', 'b'], True, {1, 2, 3}, True, True),
    'a dict member':
        (1, {'b': 2, 'c': 3}, {'b': 2, 'c': 3}, 2, True, ['b', 'c']),
    'a complex member':
        (1.0, 1.0, (1+2j), (1+1j), True, 1.0, True),
    'a tuple member':
        (2, 1, ('ab',), (1, 2, 3), True, True),
    'a list with an __init__':
        (('ab',), [], "['a', 'b']"),
    'a list of two arguments':
        'TypeError: _value_ not set in __new__, unable to create it',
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
