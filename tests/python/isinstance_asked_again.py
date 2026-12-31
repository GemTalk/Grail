"""isinstance() answers the same each time it is asked (#3823).

Grail remembers its answers between built-in types.  VALUES are asked about every
type, twice, so the second answer is a remembered one.  A class written in Python
can change its bases and its __class__, so its answers are not remembered.

EXPECTED is CPython 3.14's answers.  Run this file to compare.
"""

import enum

TYPES = {t.__name__: t for t in (
    str, int, float, bool, bytes, bytearray, list, tuple, dict, set, frozenset,
    complex, type(None), range, slice, object, type)}


class Str(str):
    pass


class Int(int):
    pass


class Dict(dict):
    pass


class Color(enum.IntEnum):
    RED = 1


VALUES = {
    'ascii': 'a', 'wide': '\u0416', 'wider': '\U0001f600', 'empty': '',
    'surrogate': '\ud800', 'joined': ''.join(['a', '\u0416']),
    'small': 1, 'large': 10 ** 30, 'small float': 1.5, 'large float': 1e300, 'nan': float('nan'),
    'True': True, 'None': None, 'bytes': b'a', 'bytearray': bytearray(b'a'),
    'list': [1], 'tuple': (1,), 'no items': (), 'dict': {1: 2}, 'globals': globals(),
    'set': {1}, 'frozenset': frozenset([1]), 'complex': 1j, 'range': range(3),
    'slice': slice(1), 'a class': int, 'a function': len,
    'Str': Str('a'), 'Int': Int(3), 'Dict': Dict(), 'enum': Color.RED,
    'type()': type('T', (int,), {})(4),
}


def kinds(value):
    return ' '.join(n for n, t in TYPES.items() if isinstance(value, t))


def groups():
    """Tuples and unions, which ask one class after another."""
    return [isinstance(v, c) for v in ('a', 1, True, None, 2.5)
            for c in ((int, bytes, str), (bytes, (list, (float, str))), int | None, (), (Str, Int))]


def bases():
    """Classes with bases that are not on one chain."""
    class A: pass
    class B: pass
    class C(B, A): pass
    class D(C): pass
    class E(A, dict): pass
    One = type('One', (A,), {})
    Two = type('Two', (B, A), {})
    all_ = A, B, C, D, E, One, Two, dict, int
    return {c.__name__: ' '.join(t.__name__ for t in all_ if isinstance(c(), t)) for c in all_[:7]}


def changing():
    """The answers for one object, as its class changes."""
    class A: pass
    class B: pass
    class C(A): pass
    x, out = C(), []

    def ask():
        out.append([isinstance(x, t) for t in (A, B, int, str)])
    ask()
    C.__bases__ = (B,)
    ask()
    C.__bases__ = (B, A)
    ask()
    x.__class__ = A
    ask()
    return out


class Claims:
    claimed = int

    @property
    def __class__(self):
        return self.claimed


def claiming():
    x, out = Claims(), []
    for claimed in (int, str, Claims, bool):
        x.claimed = claimed
        out.append([isinstance(x, t) for t in (int, str, Claims, (float, bool))])
    return out


class Meta(type):
    asked = 0

    def __instancecheck__(cls, obj):
        Meta.asked += 1
        return Meta.asked % 2 == 1


class Asks(metaclass=Meta):
    pass


r = {}
for label, value in VALUES.items():
    r[label] = kinds(value)
    r[label + ', again'] = kinds(value)
r['groups'] = groups()
r['groups, again'] = groups()
r['bases'] = bases()
r['changing'] = changing()
r['claiming'] = claiming()
r['a check of its own'] = [isinstance('a', Asks) for _ in range(4)]

EXPECTED = {
    'ascii': 'str object',
    'ascii, again': 'str object',
    'wide': 'str object',
    'wide, again': 'str object',
    'wider': 'str object',
    'wider, again': 'str object',
    'empty': 'str object',
    'empty, again': 'str object',
    'surrogate': 'str object',
    'surrogate, again': 'str object',
    'joined': 'str object',
    'joined, again': 'str object',
    'small': 'int object',
    'small, again': 'int object',
    'large': 'int object',
    'large, again': 'int object',
    'small float': 'float object',
    'small float, again': 'float object',
    'large float': 'float object',
    'large float, again': 'float object',
    'nan': 'float object',
    'nan, again': 'float object',
    'True': 'int bool object',
    'True, again': 'int bool object',
    'None': 'NoneType object',
    'None, again': 'NoneType object',
    'bytes': 'bytes object',
    'bytes, again': 'bytes object',
    'bytearray': 'bytearray object',
    'bytearray, again': 'bytearray object',
    'list': 'list object',
    'list, again': 'list object',
    'tuple': 'tuple object',
    'tuple, again': 'tuple object',
    'no items': 'tuple object',
    'no items, again': 'tuple object',
    'dict': 'dict object',
    'dict, again': 'dict object',
    'globals': 'dict object',
    'globals, again': 'dict object',
    'set': 'set object',
    'set, again': 'set object',
    'frozenset': 'frozenset object',
    'frozenset, again': 'frozenset object',
    'complex': 'complex object',
    'complex, again': 'complex object',
    'range': 'range object',
    'range, again': 'range object',
    'slice': 'slice object',
    'slice, again': 'slice object',
    'a class': 'object type',
    'a class, again': 'object type',
    'a function': 'object',
    'a function, again': 'object',
    'Str': 'str object',
    'Str, again': 'str object',
    'Int': 'int object',
    'Int, again': 'int object',
    'Dict': 'dict object',
    'Dict, again': 'dict object',
    'enum': 'int object',
    'enum, again': 'int object',
    'type()': 'int object',
    'type(), again': 'int object',
    'groups': [True, True, False, False, False, True, False, True, False, False, True, False, True, False, False, False, False, True, False, False, False, True, False, False, False],
    'groups, again': [True, True, False, False, False, True, False, True, False, False, True, False, True, False, False, False, False, True, False, False, False, True, False, False, False],
    'bases': {'A': 'A', 'B': 'B', 'C': 'A B C', 'D': 'A B C D', 'E': 'A E dict', 'One': 'A One', 'Two': 'A B Two'},
    'changing': [[True, False, False, False], [False, True, False, False], [True, True, False, False], [True, False, False, False]],
    'claiming': [[True, False, True, False], [False, True, True, False], [False, False, True, False], [True, False, True, True]],
    'a check of its own': [True, False, True, False],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
