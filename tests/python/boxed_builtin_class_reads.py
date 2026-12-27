"""A subclass of int, float or str reads the built-in's methods off the class.

Grail cannot root a Python subclass of int or float at the kernel class,
which GemStone seals, so its instances box the number: the class sits under
AbstractPyInt or AbstractPyFloat.  The str enum mixins box a string the same
way, under AbstractPyStr.  A read through the class walked that Smalltalk
chain, not CPython's MRO, which goes on to the built-in:

* ``MyInt.__add__``, ``MyInt.bit_length`` and ``MyFloat.is_integer`` raised
  AttributeError, and dir() left them out (#3106);
* on an IntEnum or a StrEnum, the enum metaclass's ``__bool__``, ``__len__``,
  ``__contains__``, ``__iter__`` and ``__getitem__`` came first, so
  ``StrEnum.__len__(member)`` raised TypeError (#2864, #3204).

And ``str.__len__(member)`` ran str's code on the box, not on its string,
and answered 0.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import enum
import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


class MyInt(int):
    pass


class MyFloat(float):
    pass


class I(enum.IntEnum):
    X = 1


class S(enum.StrEnum):
    A = 'abc'


class Flags(enum.IntFlag):
    R = 1


# The methods each built-in's own dict holds, as CPython 3.14 lists them
# (wrapper_descriptor and method_descriptor entries of vars(base)).  Fixed
# here rather than read from vars(): Grail's int.__dict__ lists names
# CPython's does not (__class__, __str__), which is another matter.
INT_METHODS = [
    '__abs__', '__add__', '__and__', '__bool__', '__ceil__', '__divmod__',
    '__eq__', '__float__', '__floor__', '__floordiv__', '__format__', '__ge__',
    '__getnewargs__', '__gt__', '__hash__', '__index__', '__int__',
    '__invert__', '__le__', '__lshift__', '__lt__', '__mod__', '__mul__',
    '__ne__', '__neg__', '__or__', '__pos__', '__pow__', '__radd__', '__rand__',
    '__rdivmod__', '__repr__', '__rfloordiv__', '__rlshift__', '__rmod__',
    '__rmul__', '__ror__', '__round__', '__rpow__', '__rrshift__', '__rshift__',
    '__rsub__', '__rtruediv__', '__rxor__', '__sizeof__', '__sub__',
    '__truediv__', '__trunc__', '__xor__', 'as_integer_ratio', 'bit_count',
    'bit_length', 'conjugate', 'is_integer', 'to_bytes']
FLOAT_METHODS = [
    '__abs__', '__add__', '__bool__', '__ceil__', '__divmod__', '__eq__',
    '__float__', '__floor__', '__floordiv__', '__format__', '__ge__',
    '__getnewargs__', '__gt__', '__hash__', '__int__', '__le__', '__lt__',
    '__mod__', '__mul__', '__ne__', '__neg__', '__pos__', '__pow__', '__radd__',
    '__rdivmod__', '__repr__', '__rfloordiv__', '__rmod__', '__rmul__',
    '__round__', '__rpow__', '__rsub__', '__rtruediv__', '__sub__',
    '__truediv__', '__trunc__', 'as_integer_ratio', 'conjugate', 'hex',
    'is_integer']
STR_METHODS = [
    '__add__', '__contains__', '__eq__', '__format__', '__ge__', '__getitem__',
    '__getnewargs__', '__gt__', '__hash__', '__iter__', '__le__', '__len__',
    '__lt__', '__mod__', '__mul__', '__ne__', '__repr__', '__rmod__',
    '__rmul__', '__sizeof__', '__str__', 'capitalize', 'casefold', 'center',
    'count', 'encode', 'endswith', 'expandtabs', 'find', 'format',
    'format_map', 'index', 'isalnum', 'isalpha', 'isascii', 'isdecimal',
    'isdigit', 'isidentifier', 'islower', 'isnumeric', 'isprintable',
    'isspace', 'istitle', 'isupper', 'join', 'ljust', 'lower', 'lstrip',
    'partition', 'removeprefix', 'removesuffix', 'replace', 'rfind', 'rindex',
    'rjust', 'rpartition', 'rsplit', 'rstrip', 'split', 'splitlines',
    'startswith', 'strip', 'swapcase', 'title', 'translate', 'upper', 'zfill']

# What the enum types define themselves, and so read as their own in CPython
# too: Enum's __repr__, Flag's operators.  __format__ and __str__ are left out
# as well -- an IntEnum or a StrEnum reads int's or str's in CPython, but
# Grail's enum types compile their own, which is another matter (#3204).
ENUM_OWN = {'__repr__', '__format__', '__str__'}
FLAG_OWN = ENUM_OWN | {'__and__', '__or__', '__xor__', '__rand__', '__ror__',
                       '__rxor__', '__invert__'}


def not_the_base_s(cls, base, names):
    """Which of names a read off cls does not answer as base's."""
    out = []
    for n in names:
        try:
            if getattr(cls, n) is not getattr(base, n):
                out.append(n)
        except AttributeError:
            out.append(n + ' (AttributeError)')
    return out


r['a subclass of int reads every int method as int'] = not_the_base_s(
    MyInt, int, INT_METHODS)
r['a subclass of float reads every float method as float'] = not_the_base_s(
    MyFloat, float, FLOAT_METHODS)
r['an IntEnum reads int methods as int'] = not_the_base_s(
    I, int, [n for n in INT_METHODS if n not in ENUM_OWN])
r['an IntFlag reads int methods as int'] = not_the_base_s(
    Flags, int, [n for n in INT_METHODS if n not in FLAG_OWN])
r['a StrEnum reads str methods as str'] = not_the_base_s(
    S, str, [n for n in STR_METHODS if n not in ENUM_OWN])

r['the reads the issue names'] = [
    outcome(lambda: MyInt.__add__ is int.__add__),
    outcome(lambda: MyInt.bit_length is int.bit_length),
    outcome(lambda: hasattr(MyInt, 'bit_length')),
    outcome(lambda: MyFloat.is_integer is float.is_integer),
    outcome(lambda: I.__bool__ is int.__bool__),
    outcome(lambda: S.__len__ is str.__len__),
    outcome(lambda: S.__contains__ is str.__contains__),
    outcome(lambda: S.__iter__ is str.__iter__),
    outcome(lambda: S.__getitem__ is str.__getitem__),
]

r['calls through the subclass'] = [
    outcome(lambda: MyInt.__add__(MyInt(1), 2)),
    outcome(lambda: MyInt.bit_length(MyInt(5))),
    outcome(lambda: MyInt.to_bytes(MyInt(258), 2, 'big')),
    outcome(lambda: MyFloat.is_integer(MyFloat(2.0))),
    outcome(lambda: MyFloat.__add__(MyFloat(1.5), 1)),
    outcome(lambda: I.__bool__(I.X)),
    outcome(lambda: I.__add__(I.X, 1)),
    outcome(lambda: S.__len__(S.A)),
    outcome(lambda: S.__contains__(S.A, 'b')),
    outcome(lambda: list(S.__iter__(S.A))),
    outcome(lambda: S.__getitem__(S.A, 1)),
    outcome(lambda: S.upper(S.A)),
]

r["str's methods called on a StrEnum member"] = [
    outcome(lambda: str.__len__(S.A)),
    outcome(lambda: str.__contains__(S.A, 'b')),
    outcome(lambda: str.__getitem__(S.A, 1)),
    outcome(lambda: str.__mod__(S.A, ()) == 'abc'),
    outcome(lambda: list(str.__iter__(S.A))),
    outcome(lambda: str.__eq__(S.A, 'abc')),
    outcome(lambda: str.__hash__(S.A) == hash('abc')),
    outcome(lambda: str.upper(S.A)),
]

r['what int and str lack is still the metaclass'] = [
    outcome(lambda: [m.name for m in I.__iter__()]),
    outcome(lambda: I.__len__()),
    outcome(lambda: I.__contains__(I.X)),
    outcome(lambda: [m.name for m in S.__reversed__()]),
    outcome(lambda: MyInt.__iter__),
    outcome(lambda: MyInt.__len__),
]


class Own(int):
    def bit_length(self):
        return 'own def'

    @classmethod
    def to_bytes(cls):
        return 'own classmethod'

    @staticmethod
    def conjugate():
        return 'own staticmethod'

    real = 'own attribute'


class OwnEnum(enum.IntEnum):
    X = 1

    def bit_length(self):
        return 'enum def'


class Sub(Own):
    pass


r["a class's own definition comes before the built-in's"] = [
    outcome(lambda: Own.bit_length(Own(3))),
    outcome(lambda: Own.to_bytes()),
    outcome(lambda: Own.conjugate()),
    outcome(lambda: Own.real),
    outcome(lambda: Sub.bit_length(Sub(3))),
    outcome(lambda: Sub.to_bytes()),
    outcome(lambda: OwnEnum.bit_length(OwnEnum.X)),
    outcome(lambda: Own.__add__ is int.__add__),
]

r['dir() lists the built-in'] = [
    outcome(lambda: 'bit_length' in dir(MyInt)),
    outcome(lambda: sorted(set(dir(int)) - set(dir(MyInt)))),
    outcome(lambda: 'is_integer' in dir(MyFloat)),
    outcome(lambda: sorted(set(dir(float)) - set(dir(MyFloat)))),
]

EXPECTED = {
    'a StrEnum reads str methods as str': [],
    "a class's own definition comes before the built-in's": ['own def', 'own classmethod', 'own staticmethod', 'own attribute', 'own def', 'own classmethod', 'enum def', True],
    'a subclass of float reads every float method as float': [],
    'a subclass of int reads every int method as int': [],
    'an IntEnum reads int methods as int': [],
    'an IntFlag reads int methods as int': [],
    'calls through the subclass': [3, 3, b'\x01\x02', True, 2.5, True, 2, 3, True, ['a', 'b', 'c'], 'b', 'ABC'],
    'dir() lists the built-in': [True, [], True, []],
    "str's methods called on a StrEnum member": [3, True, 'b', True, ['a', 'b', 'c'], True, True, 'ABC'],
    'the reads the issue names': [True, True, True, True, True, True, True, True, True],
    'what int and str lack is still the metaclass': [['X'], 1, True, ['A'], 'AttributeError', 'AttributeError'],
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
