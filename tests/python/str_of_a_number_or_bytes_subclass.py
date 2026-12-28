"""str() of an int or float subclass is its repr(); of a bytes or bytearray
subclass it is the bytes' own rendering.

CPython's int and float have no ``__str__`` of their own: their str is
object's, which calls repr(), so a subclass's ``__repr__`` is what str(),
format() with an empty spec, ``%s`` and an f-string show.  Grail answered the
number's string, ignoring the subclass (#3396).

bytes and bytearray are the other way round: each has a ``__str__`` of its own
(bytes_str, bytearray_str) that renders the bytes, without calling a
subclass's ``__repr__``.  Grail called it.  bytearray's names the instance's
class, as its repr does.

IntEnum and IntFlag members still str as their int, whatever ``__repr__``
says: enum sets their ``__str__`` to int's repr (ReprEnum).  So does any
ReprEnum mixed with int or float, unless it defines ``__str__``.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import enum
import http
import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


class RInt(int):
    def __repr__(self):
        return 'RInt!'


class RFloat(float):
    def __repr__(self):
        return 'RFloat!'


class RBytes(bytes):
    def __repr__(self):
        return 'RBytes!'


class RBytearray(bytearray):
    def __repr__(self):
        return 'RBytearray!'


class PlainInt(int):
    pass


class PlainFloat(float):
    pass


class PlainBytes(bytes):
    pass


class PlainBytearray(bytearray):
    pass


class SInt(int):
    def __repr__(self):
        return 'SInt-repr'

    def __str__(self):
        return 'SInt-str'


class SFloat(float):
    def __repr__(self):
        return 'SFloat-repr'

    def __str__(self):
        return 'SFloat-str'


def renderings(v):
    """Every way of asking for v's string."""
    return [outcome(lambda: str(v)),
            outcome(lambda: format(v, '')),
            outcome(lambda: '%s' % (v,)),
            outcome(lambda: f'{v}'),
            outcome(lambda: f'{v!s}'),
            outcome(lambda: '{}'.format(v)),
            outcome(lambda: '{!s}'.format(v)),
            outcome(lambda: repr(v)),
            outcome(lambda: str([v]))]


r['int subclass with __repr__'] = renderings(RInt(2))
r['float subclass with __repr__'] = renderings(RFloat(1.5))
r['bytes subclass with __repr__'] = renderings(RBytes(b'a'))
r['bytearray subclass with __repr__'] = renderings(RBytearray(b'a'))
r['int subclass without __repr__'] = renderings(PlainInt(2))
r['float subclass without __repr__'] = renderings(PlainFloat(1.5))
r['bytes subclass without __repr__'] = renderings(PlainBytes(b'a'))
r['bytearray subclass without __repr__'] = renderings(PlainBytearray(b'a'))
r['int subclass with __str__ and __repr__'] = renderings(SInt(2))
r['float subclass with __str__ and __repr__'] = renderings(SFloat(1.5))
r['an int subclass with a negative value'] = renderings(PlainInt(-7))
r['a float subclass with an integral value'] = renderings(PlainFloat(2.0))
r['a big int subclass value'] = outcome(lambda: str(PlainInt(10 ** 30)))
r['a quote in a bytes subclass'] = renderings(PlainBytes(b"it's"))
r['a quote in a bytearray subclass'] = renderings(PlainBytearray(b"it's"))
r['the plain types'] = [str(2), str(1.5), str(b'a'), str(bytearray(b'a')), str(True)]

r['a numeric spec formats the value'] = [
    outcome(lambda: format(RInt(2), 'd')),
    outcome(lambda: format(RInt(2), '>4')),
    outcome(lambda: format(RFloat(1.5), '.2f')),
    outcome(lambda: '%d' % RInt(2)),
    outcome(lambda: '%.1f' % RFloat(1.5)),
    outcome(lambda: '%r' % (RInt(2),)),
]

r['called through the type'] = [
    outcome(lambda: int.__str__(RInt(2))),
    outcome(lambda: float.__str__(RFloat(1.5))),
    outcome(lambda: object.__str__(RInt(2))),
    outcome(lambda: bytes.__str__(RBytes(b'a'))),
    outcome(lambda: bytearray.__str__(RBytearray(b'a'))),
]

# int's and float's namespaces are left out: Grail still lists __str__ in them
# (#3230), though int.__str__ reads as object's.
r['bytes and bytearray define __str__'] = [
    '__str__' in bytes.__dict__,
    '__str__' in bytearray.__dict__,
    bytearray.__str__ is bytes.__str__,
]


class Color(enum.IntEnum):
    RED = 1

    def __repr__(self):
        return 'Color!'


class Perm(enum.IntFlag):
    R = 4
    W = 2


class Mixed(int, enum.Enum):
    A = 1


r['an IntEnum member is its int'] = renderings(Color.RED)
r['an IntFlag member is its int'] = [str(Perm.R), f'{Perm.R}', str(Perm.R | Perm.W),
                                     format(Perm.W, '')]
r['an int and Enum mixin is its name'] = [str(Mixed.A), f'{Mixed.A}', format(Mixed.A, '')]
r['an HTTPStatus is its int'] = [str(http.HTTPStatus.OK), f'{http.HTTPStatus.NOT_FOUND}']


class FloatRepr(float, enum.ReprEnum):
    A = 1.5


class IntRepr(int, enum.ReprEnum):
    A = 3


class FloatReprStr(float, enum.ReprEnum):
    A = 2.5

    def __str__(self):
        return 'custom'


class FloatReprFormat(float, enum.ReprEnum):
    A = 2.5

    def __format__(self, spec):
        return 'FMT'


FloatReprFunctional = enum.ReprEnum('FloatReprFunctional', {'A': 4.25}, type=float)


def member_renderings(m):
    return [str(m), format(m), '%s' % m, f'{m}', f'{m!s}', repr(m), f'{m:>6}']


r['a float ReprEnum member is its float'] = member_renderings(FloatRepr.A)
r['an int ReprEnum member is its int'] = member_renderings(IntRepr.A)
r['a float ReprEnum with __str__ keeps it'] = member_renderings(FloatReprStr.A)
r['a float ReprEnum with __format__ keeps the float str'] = member_renderings(FloatReprFormat.A)
r['a functional float ReprEnum member is its float'] = member_renderings(FloatReprFunctional.A)


def named_constants():
    import re._constants as c
    return [str(c.MAXREPEAT), str(c.LITERAL), repr(c.LITERAL), f'{c.LITERAL}', '%d' % c.LITERAL]


r["re's named constants show their names"] = outcome(named_constants)


EXPECTED = {
    'a big int subclass value': '1000000000000000000000000000000',
    'a float ReprEnum member is its float': ['1.5', '1.5', '1.5', '1.5', '1.5', '<FloatRepr.A: 1.5>', '   1.5'],
    'a float ReprEnum with __format__ keeps the float str': ['2.5', 'FMT', '2.5', 'FMT', '2.5', '<FloatReprFormat.A: 2.5>', 'FMT'],
    'a float ReprEnum with __str__ keeps it': ['custom', 'custom', 'custom', 'custom', 'custom', '<FloatReprStr.A: 2.5>', '   2.5'],
    'a float subclass with an integral value': ['2.0', '2.0', '2.0', '2.0', '2.0', '2.0', '2.0', '2.0', '[2.0]'],
    'a functional float ReprEnum member is its float': ['4.25', '4.25', '4.25', '4.25', '4.25', '<FloatReprFunctional.A: 4.25>', '  4.25'],
    'a numeric spec formats the value': ['2', '   2', '1.50', '2', '1.5', 'RInt!'],
    'a quote in a bytearray subclass': ['PlainBytearray(b"it\\\'s")', 'PlainBytearray(b"it\\\'s")', 'PlainBytearray(b"it\\\'s")', 'PlainBytearray(b"it\\\'s")', 'PlainBytearray(b"it\\\'s")', 'PlainBytearray(b"it\\\'s")', 'PlainBytearray(b"it\\\'s")', 'PlainBytearray(b"it\\\'s")', '[PlainBytearray(b"it\\\'s")]'],
    'a quote in a bytes subclass': ['b"it\'s"', 'b"it\'s"', 'b"it\'s"', 'b"it\'s"', 'b"it\'s"', 'b"it\'s"', 'b"it\'s"', 'b"it\'s"', '[b"it\'s"]'],
    'an HTTPStatus is its int': ['200', '404'],
    'an IntEnum member is its int': ['1', '1', '1', '1', '1', '1', '1', 'Color!', '[Color!]'],
    'an IntFlag member is its int': ['4', '4', '6', '2'],
    'an int ReprEnum member is its int': ['3', '3', '3', '3', '3', '<IntRepr.A: 3>', '     3'],
    'an int and Enum mixin is its name': ['Mixed.A', 'Mixed.A', 'Mixed.A'],
    'an int subclass with a negative value': ['-7', '-7', '-7', '-7', '-7', '-7', '-7', '-7', '[-7]'],
    'bytearray subclass with __repr__': ["RBytearray(b'a')", "RBytearray(b'a')", "RBytearray(b'a')", "RBytearray(b'a')", "RBytearray(b'a')", "RBytearray(b'a')", "RBytearray(b'a')", 'RBytearray!', '[RBytearray!]'],
    'bytearray subclass without __repr__': ["PlainBytearray(b'a')", "PlainBytearray(b'a')", "PlainBytearray(b'a')", "PlainBytearray(b'a')", "PlainBytearray(b'a')", "PlainBytearray(b'a')", "PlainBytearray(b'a')", "PlainBytearray(b'a')", "[PlainBytearray(b'a')]"],
    'bytes and bytearray define __str__': [True, True, False],
    'bytes subclass with __repr__': ["b'a'", "b'a'", "b'a'", "b'a'", "b'a'", "b'a'", "b'a'", 'RBytes!', '[RBytes!]'],
    'bytes subclass without __repr__': ["b'a'", "b'a'", "b'a'", "b'a'", "b'a'", "b'a'", "b'a'", "b'a'", "[b'a']"],
    'called through the type': ['RInt!', 'RFloat!', 'RInt!', "b'a'", "RBytearray(b'a')"],
    'float subclass with __repr__': ['RFloat!', 'RFloat!', 'RFloat!', 'RFloat!', 'RFloat!', 'RFloat!', 'RFloat!', 'RFloat!', '[RFloat!]'],
    'float subclass with __str__ and __repr__': ['SFloat-str', 'SFloat-str', 'SFloat-str', 'SFloat-str', 'SFloat-str', 'SFloat-str', 'SFloat-str', 'SFloat-repr', '[SFloat-repr]'],
    'float subclass without __repr__': ['1.5', '1.5', '1.5', '1.5', '1.5', '1.5', '1.5', '1.5', '[1.5]'],
    'int subclass with __repr__': ['RInt!', 'RInt!', 'RInt!', 'RInt!', 'RInt!', 'RInt!', 'RInt!', 'RInt!', '[RInt!]'],
    'int subclass with __str__ and __repr__': ['SInt-str', 'SInt-str', 'SInt-str', 'SInt-str', 'SInt-str', 'SInt-str', 'SInt-str', 'SInt-repr', '[SInt-repr]'],
    'int subclass without __repr__': ['2', '2', '2', '2', '2', '2', '2', '2', '[2]'],
    "re's named constants show their names": ['MAXREPEAT', 'LITERAL', 'LITERAL', 'LITERAL', '16'],
    'the plain types': ['2', '1.5', "b'a'", "bytearray(b'a')", 'True'],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)
