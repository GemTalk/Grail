"""``type.__or__`` and ``type.__ror__`` are type's slot wrappers, read off type
or a metaclass and called with the class as their first argument.

CPython finds ``__or__`` in type's own ``__dict__`` before it asks type's
metaclass (which is type again), so ``type.__or__`` is the unbound
``wrapper_descriptor``: ``type.__or__(int, str)`` is ``int | str``, and
``type.__or__.__get__(int, type)`` binds int.  Grail implements ``cls | other``
on every class's own side, and a read of ``type.__or__`` found that method
bound to type: the unbound call got one argument too many, ``__get__(int,
type)`` bound type, and a class whose ``__new__`` is ``type.__or__`` could
not be called (#2887, test_inspect test_signature_on_class_with_new).

A metaclass's own ``__or__`` and ``__ror__`` answer before type's, as CPython
looks them up on type(cls): ``Y | int`` with Y's metaclass defining
``__or__`` calls it, and ``int | C`` calls C's metaclass's ``__ror__`` first
when that metaclass is a proper subtype of int's (type) -- the subclass
priority rule every binary operator has.  Grail built the union in both.

A TypeError about a class names its metaclass, as ``type(C).__name__`` does:
``'M' object is not iterable``, where Grail said ``'type'`` for every class.

``cls | other`` itself, ``isinstance`` with a union, typing's unions and an
int's ``__or__`` are checked as CONTROLS, already right and kept that way.

A union's repr names its classes' module, which is ``__main__`` when this
file runs as a script and not when it is imported, so the rows compare a
union's args rather than its repr.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import inspect
import sys
import typing

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def message(f):
    """The message of the exception f raises, or what it answered instead."""
    try:
        return f()
    except Exception as e:
        return str(e)


def args(u):
    """A union's members' names, or what the call answered instead."""
    if isinstance(u, typing.Union):
        return tuple(a.__name__ for a in typing.get_args(u))
    return u


def described(d):
    return [type(d).__name__, repr(d), d.__objclass__ is type, d.__name__,
            d.__qualname__, d is getattr(type, d.__name__),
            vars(type).get(d.__name__) is d, str(inspect.signature(d))]


class M(type):
    pass


class X(metaclass=M):
    pass


class Logging(type):
    def __or__(cls, other):
        return ('Logging', args(super().__or__(other)))


class Y(metaclass=Logging):
    pass


class N:
    __new__ = type.__or__


class M1(type):
    def __or__(cls, o):
        return ('M1.or', cls.__name__)

    def __ror__(cls, o):
        return ('M1.ror', cls.__name__)


class M2(M1):
    def __ror__(cls, o):
        return ('M2.ror', cls.__name__)


class M3(M1):
    pass


class Declines(type):
    def __ror__(cls, o):
        return NotImplemented


class Stored(type):
    pass


Stored.__ror__ = lambda cls, o: ('Stored.ror', cls.__name__)


class C1(metaclass=M1):
    pass


class C2(metaclass=M2):
    pass


class C3(metaclass=M3):
    pass


class CD(metaclass=Declines):
    pass


class CS(metaclass=Stored):
    pass


r['type.__or__ read off type'] = outcome(lambda: described(type.__or__))
r['type.__ror__ read off type'] = outcome(lambda: described(type.__ror__))

r['called unbound'] = [
    outcome(lambda: args(type.__or__(int, str))),
    outcome(lambda: args(type.__ror__(int, str))),
    outcome(lambda: type.__or__(int, 5)),
    outcome(lambda: type.__or__(3, int)),
    outcome(lambda: type.__or__(int)),
]

r['__get__ binds the class'] = [
    outcome(lambda: type.__or__.__get__(int, type).__self__ is int),
    outcome(lambda: args(type.__or__.__get__(int, type)(str))),
    outcome(lambda: args(type.__ror__.__get__(int, type)(str))),
    outcome(lambda: type.__or__.__get__(None, type) is type.__or__),
]

r['a class whose __new__ is type.__or__'] = outcome(lambda: args(N(int)))

r['a metaclass reads type\'s'] = [
    outcome(lambda: M.__or__ is type.__or__),
    outcome(lambda: args(M.__or__(X, int))),
    outcome(lambda: args(M.__ror__(X, int))),
    outcome(lambda: args(X.__or__(int))),
]

r['super() in a metaclass __or__'] = outcome(lambda: Y | int)

r['a metaclass __ror__ goes first'] = [
    outcome(lambda: int | C2),
    outcome(lambda: C1 | C2),
    outcome(lambda: C2 | C1),
    outcome(lambda: C1 | C3),
    outcome(lambda: args(int | CD)),
    outcome(lambda: args(CD | int)),
    outcome(lambda: int | CS),
    outcome(lambda: 3 | C2),
    outcome(lambda: None | C2),
    outcome(lambda: C1 | None),
    outcome(lambda: args(type.__or__(int, C2))),
]

r['a TypeError names the metaclass'] = [
    message(lambda: iter(X)),
    message(lambda: X + 1),
    message(lambda: next(X)),
    message(lambda: len(C1)),
    message(lambda: int.__add__(X, 1)),
    message(lambda: iter(int)),
]

r['unions, unchanged'] = [
    args(int | str), args(type | int), args(X | None), args(M | int),
    args(int | str | None), isinstance(3, int | str),
    typing.Optional[int] == (int | None), int.__or__(3, 5),
    bool.__or__(True, False),
]

EXPECTED = {
    '__get__ binds the class': [True, ('int', 'str'), ('str', 'int'), True],
    'a TypeError names the metaclass': ["'M' object is not iterable", "unsupported operand type(s) for +: 'M' and 'int'", "'M' object is not an iterator", "object of type 'M1' has no len()", "descriptor '__add__' requires a 'int' object but received a 'M'", "'type' object is not iterable"],
    'a class whose __new__ is type.__or__': ('N', 'int'),
    'a metaclass __ror__ goes first': [('M2.ror', 'C2'), ('M2.ror', 'C2'), ('M1.or', 'C2'), ('M1.or', 'C1'), ('int', 'CD'), ('CD', 'int'), ('Stored.ror', 'CS'), ('M2.ror', 'C2'), ('M2.ror', 'C2'), ('M1.or', 'C1'), ('int', 'C2')],
    "a metaclass reads type's": [True, ('X', 'int'), ('int', 'X'), ('X', 'int')],
    'called unbound': [('int', 'str'), ('str', 'int'), NotImplemented, 'TypeError', 'TypeError'],
    'super() in a metaclass __or__': ('Logging', ('Y', 'int')),
    'type.__or__ read off type': ['wrapper_descriptor', "<slot wrapper '__or__' of 'type' objects>", True, '__or__', 'type.__or__', True, True, '(self, value, /)'],
    'type.__ror__ read off type': ['wrapper_descriptor', "<slot wrapper '__ror__' of 'type' objects>", True, '__ror__', 'type.__ror__', True, True, '(self, value, /)'],
    'unions, unchanged': [('int', 'str'), ('type', 'int'), ('X', 'NoneType'), ('M', 'int'), ('int', 'str', 'NoneType'), True, True, 7, True],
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
