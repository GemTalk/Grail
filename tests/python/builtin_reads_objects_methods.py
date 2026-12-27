"""A built-in type with no method of a name in CPython reads object's.

CPython's int and str define no ``__init__``, and int, bool, float, complex,
list, tuple, range, slice and NoneType no ``__str__``: their tp_init or
tp_str is object's, so ``int.__init__ is object.__init__`` and
``list.__str__ is object.__str__``.  The builtin iterators (enumerate,
filter, map, reversed, zip, list_iterator, str_iterator) have no
``__repr__``.  A Python class over one of them reads the same.

Grail's types carry such methods of their own (int's and str's ``__init__``
only accept the constructor's argument; the ``__str__`` methods answer the
repr), so the reads above answered int's, list's or the iterator's handle
(#3230).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import collections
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


class MyStr(str):
    pass


class MyList(list):
    pass


class MyTuple(tuple):
    pass


class MyBytes(bytes):
    pass


NT = collections.namedtuple('NT', 'a b')


class OwnInt(int):
    def __init__(self, *args):
        pass

    def __str__(self):
        return 'own'


class R(int):
    def __repr__(self):
        return 'R!'


class RL(list):
    def __repr__(self):
        return 'RL!'


def not_objects(name, classes):
    """The classes whose read of name is NOT object's."""
    return [c.__name__ for c in classes
            if getattr(c, name) is not getattr(object, name)]


def objects(name, classes):
    """The classes whose read of name IS object's."""
    return [c.__name__ for c in classes
            if getattr(c, name) is getattr(object, name)]


r['__init__ is object.__init__'] = not_objects(
    '__init__', [int, bool, str, MyInt, MyStr, NT, R])

r['__str__ is object.__str__'] = not_objects(
    '__str__', [int, bool, float, complex, list, tuple, range, slice, type(None),
                MyInt, MyFloat, MyList, MyTuple, NT, R, RL])

r["the builtin iterators' __repr__ is object.__repr__"] = not_objects(
    '__repr__', [enumerate, filter, map, reversed, zip,
                 type(iter([])), type(iter(''))])

# The types that DO have one of their own keep it, and so does a class that
# defines its own.
r['__init__ of its own'] = objects(
    '__init__', [list, dict, set, bytearray, Exception, OwnInt])
r['__str__ of its own'] = objects(
    '__str__', [str, bytes, bytearray, MyStr, MyBytes, Exception, OwnInt])
r['__repr__ of its own'] = objects(
    '__repr__', [int, float, list, tuple, range, slice, R, RL])

# dir() still lists the names, from object.
r['dir() still lists them'] = [
    [t.__name__ for t in (int, str, list, tuple, float, range, enumerate, type(None))
     if not {'__init__', '__str__', '__repr__'} <= set(dir(t))],
    [t.__name__ for t in (MyInt, MyList, NT) if not {'__init__', '__str__'} <= set(dir(t))],
]

r["calls through object's handle"] = [
    outcome(lambda: int.__str__(5)),
    outcome(lambda: int.__str__(True)),
    outcome(lambda: bool.__str__(False)),
    outcome(lambda: float.__str__(1.5)),
    outcome(lambda: complex.__str__(1 - 2j)),
    outcome(lambda: list.__str__([1, 'a'])),
    outcome(lambda: tuple.__str__((1,))),
    outcome(lambda: range.__str__(range(2))),
    outcome(lambda: slice.__str__(slice(1, 2))),
    outcome(lambda: type(None).__str__(None)),
    outcome(lambda: bytes.__str__(b'a')),
    outcome(lambda: bytearray.__str__(bytearray(b'a'))),
    outcome(lambda: int.__init__(5)),
    outcome(lambda: int.__init__(5, 'x')),
    outcome(lambda: str.__init__('a', 'b')),
    outcome(lambda: MyInt.__str__(MyInt(7))),
    outcome(lambda: NT.__str__(NT(1, 2))),
]

# object.__str__ is repr(): read off int or list, it runs a subclass's
# __repr__.
r["object's __str__ runs the subclass's __repr__"] = [
    outcome(lambda: int.__str__(R(2))),
    outcome(lambda: list.__str__(RL([1]))),
    outcome(lambda: object.__str__(R(2))),
]

r["the handle is object's"] = [
    int.__init__.__qualname__,
    str.__init__.__qualname__,
    int.__str__.__qualname__,
    list.__str__.__objclass__ is object,
    repr(tuple.__str__),
    repr(enumerate.__repr__),
    int.__str__.__doc__ == object.__str__.__doc__,
]


EXPECTED = {
    '__init__ is object.__init__': [],
    '__init__ of its own': [],
    '__repr__ of its own': [],
    '__str__ is object.__str__': [],
    '__str__ of its own': [],
    "calls through object's handle": ['5', 'True', 'False', '1.5', '(1-2j)', "[1, 'a']", '(1,)', 'range(0, 2)', 'slice(1, 2, None)', 'None', "b'a'", "bytearray(b'a')", None, None, None, '7', 'NT(a=1, b=2)'],
    'dir() still lists them': [[], []],
    "object's __str__ runs the subclass's __repr__": ['R!', 'RL!', 'R!'],
    "the builtin iterators' __repr__ is object.__repr__": [],
    "the handle is object's": ['object.__init__', 'object.__init__', 'object.__str__', True, "<slot wrapper '__str__' of 'object' objects>", "<slot wrapper '__repr__' of 'object' objects>", True],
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
