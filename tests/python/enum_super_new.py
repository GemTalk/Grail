"""super().__new__ in an enum's own __new__ reaches what comes next in the MRO (#3913).

With a data type listed before Enum that is the data type's __new__, and CPython
runs it.  Enum's own refuses, and EnumType puts Enum's on every enum class it
makes, so below IntEnum, StrEnum or an enum of one's own super() is refused.

EXPECTED is CPython 3.14's answers.  Run this file to compare, or with --emit to
print them.
"""

import datetime
import enum
import sys
from enum import Enum, Flag, IntEnum, IntFlag, StrEnum

r = {}


def attempt(f, *args):
    try:
        return f(*args)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def by_super(bases, *values):
    def make():
        class E(*bases):
            def __new__(cls, *x):
                o = super().__new__(cls, *x)
                o._value_ = x[0]
                return o
            ONE = values[0]
            TWO = values[1]
        return [type(E.ONE.value).__name__, E.ONE.value, E.TWO.value, E(E.TWO.value) is E.TWO,
                [m.name for m in E], isinstance(E.ONE, bases[0])]
    return attempt(make)


class MyInt(int):
    def __new__(cls, *x): return super().__new__(cls, *x)
class PlainInt(int): pass
class Mixin:
    def twice(self): return self * 2
class NewMixin:
    def __new__(cls, *x):
        o = object.__new__(cls)
        o.seen = x
        return o
class Memberless(int, Enum): pass
class MemberlessOwn(int, Enum):
    def __new__(cls, x):
        o = int.__new__(cls, x)
        o._value_ = x * 10
        return o


r['int'] = by_super((int, Enum), 1, 2)
r['int with a base'] = by_super((int, Enum), ('ff', 16), ('11', 2))
r['str'] = by_super((str, Enum), 'a', 'b')
r['float'] = by_super((float, Enum), 1.5, 2.5)
r['date'] = by_super((datetime.date, Enum), (2026, 1, 2), (2027, 1, 2))
r['time'] = by_super((datetime.time, Enum), (1, 2), (3, 4))
r['datetime'] = by_super((datetime.datetime, Enum), (2026, 1, 2), (2027, 1, 2))
r['timedelta'] = by_super((datetime.timedelta, Enum), 1, 2)
r['int, Flag'] = by_super((int, Flag), 1, 2)
r['int subclass'] = by_super((PlainInt, Enum), 1, 2)
r['int subclass with __new__'] = by_super((MyInt, Enum), 1, 2)
r['mixin then int'] = by_super((Mixin, int, Enum), 1, 2)
r['mixin with __new__'] = by_super((NewMixin, Enum), 1, 2)
r['int then mixin'] = by_super((int, Mixin, Enum), 1, 2)
r['refused'] = [by_super(b, *v) for b, v in (
    ((Enum,), (1, 2)), ((IntEnum,), (1, 2)), ((StrEnum,), ('a', 'b')), ((Flag,), (1, 2)),
    ((IntFlag,), (1, 2)), ((Mixin, Enum), (1, 2)), ((Memberless,), (1, 2)),
    ((MemberlessOwn,), (1, 2)), ((Mixin, IntEnum), (1, 2)))]


def explicit(bases, *values):
    def make():
        class E(*bases):
            def __new__(cls, *x):
                o = super(cls, cls).__new__(cls, *x)
                o._value_ = x[0]
                return o
            ONE = values[0]
        return E.ONE.value
    return attempt(make)


def through_two():
    class Base(int, Enum):
        def __new__(cls, x):
            o = super().__new__(cls, x)
            o._value_ = x + 100
            return o
    class E(Base):
        ONE = 1
        TWO = 2
    return [E.ONE.value, E.TWO.value, E(101) is E.ONE]


def number():
    class N(int, Enum):
        def __new__(cls, x, label):
            o = super().__new__(cls, x)
            o._value_ = x
            o.label = label
            return o
        ONE = 1, 'one'
        TWO = 2, 'two'
    return [N.ONE + N.TWO, N.TWO.label, N(1) is N.ONE, N.ONE < N.TWO, N.ONE == 1, int(N.TWO)]


r['super(cls, cls)'] = [explicit((int, Enum), 5), explicit((Enum,), 5), explicit((IntEnum,), 5)]
r['inherited __new__'] = attempt(through_two)
r['more attributes'] = attempt(number)

EXPECTED = {
    'int':
        ['int', 1, 2, True, ['ONE', 'TWO'], True],
    'int with a base':
        ['str', 'ff', '11', True, ['ONE', 'TWO'], True],
    'str':
        ['str', 'a', 'b', True, ['ONE', 'TWO'], True],
    'float':
        ['float', 1.5, 2.5, True, ['ONE', 'TWO'], True],
    'date':
        ['int', 2026, 2027, True, ['ONE', 'TWO'], True],
    'time':
        ['int', 1, 3, True, ['ONE', 'TWO'], True],
    'datetime':
        ['int', 2026, 2027, True, ['ONE', 'TWO'], True],
    'timedelta':
        ['int', 1, 2, True, ['ONE', 'TWO'], True],
    'int, Flag':
        ['int', 1, 2, True, ['ONE', 'TWO'], True],
    'int subclass':
        ['int', 1, 2, True, ['ONE', 'TWO'], True],
    'int subclass with __new__':
        ['int', 1, 2, True, ['ONE', 'TWO'], True],
    'mixin then int':
        ['int', 1, 2, True, ['ONE', 'TWO'], True],
    'mixin with __new__':
        ['int', 1, 2, True, ['ONE', 'TWO'], True],
    'int then mixin':
        ['int', 1, 2, True, ['ONE', 'TWO'], True],
    'refused':
        ['TypeError: do not use `super().__new__; call the appropriate __new__ directly', 'TypeError: do not use `super().__new__; call the appropriate __new__ directly', 'TypeError: do not use `super().__new__; call the appropriate __new__ directly', 'TypeError: do not use `super().__new__; call the appropriate __new__ directly', 'TypeError: do not use `super().__new__; call the appropriate __new__ directly', 'TypeError: do not use `super().__new__; call the appropriate __new__ directly', 'TypeError: do not use `super().__new__; call the appropriate __new__ directly', 'TypeError: do not use `super().__new__; call the appropriate __new__ directly', 'TypeError: do not use `super().__new__; call the appropriate __new__ directly'],
    'super(cls, cls)':
        [5, 'TypeError: do not use `super().__new__; call the appropriate __new__ directly', 'TypeError: do not use `super().__new__; call the appropriate __new__ directly'],
    'inherited __new__':
        [101, 102, True],
    'more attributes':
        [3, 'two', True, True, True, 2],
}

RESULTS = {name: r.get(name) == EXPECTED[name] for name in EXPECTED}
RESULTS['every row has an expected value'] = set(r) == set(EXPECTED)


def mismatches():
    return ['%s: got %r, not %r' % (name, r.get(name), EXPECTED.get(name))
            for name, passed in RESULTS.items() if not passed]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        print('EXPECTED = {')
        for name in r:
            print('    %r:\n        %r,' % (name, r[name]))
        print('}')
        sys.exit()
    for name, passed in RESULTS.items():
        print(('OK   ' if passed else 'FAIL ') + name
              + ('' if passed else '\n     got      %r\n     expected %r'
                 % (r.get(name), EXPECTED.get(name))))
