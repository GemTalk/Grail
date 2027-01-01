"""__subclasses__() and ABC checks after classes come and go.

Both used to scan every class in the database for each question (#3923).
Grail now keeps the kernel's class hierarchy for the session, and
_check_methods keeps object's __dict__, so this checks that neither answers
from before a change.

Every value was printed by CPython.
"""

import collections.abc as cabc
import dataclasses
import gc

r = {}


class Base:
    pass


r['none yet'] = Base.__subclasses__()


class One(Base):
    pass


r['one'] = [c.__name__ for c in Base.__subclasses__()]
Two = type('Two', (Base,), {})


class Three(One, cabc.Sized):
    def __len__(self):
        return 3


r['two'] = [c.__name__ for c in Base.__subclasses__()]
r['of a subclass'] = [c.__name__ for c in One.__subclasses__()]
r['a second base'] = Three in cabc.Sized.__subclasses__()


class MyList(list):
    pass


r['a built-in'] = (MyList in list.__subclasses__(), MyList in object.__subclasses__(),
                   OSError in Exception.__subclasses__())


class MyInt(int):
    pass


class MyStr(str):
    pass


class MyFloat(float):
    pass


r['int, str and float'] = [
    [c.__name__ for c in b.__subclasses__()
     if c in (bool, MyInt, MyStr, MyFloat, int, float, str)]
    for b in (int, str, float)]
r['not a subclass'] = (bytearray in bytes.__subclasses__(),
                       bool in object.__subclasses__(),
                       dict in dict.__subclasses__())
r['object'] = [c in object.__subclasses__() for c in (Base, One, MyList, MyInt)]


@dataclasses.dataclass(slots=True)
class Slotted:
    x: int

    def method(self):
        return self.x


@dataclasses.dataclass(slots=True)
class SlottedOne(Base, cabc.Sized):
    x: int

    def __len__(self):
        return self.x


gc.collect()
r['a class that dataclass replaced'] = [
    [c is k for c in b.__subclasses__() if c.__name__ == k.__name__]
    for b, k in ((object, Slotted), (Base, SlottedOne), (cabc.Sized, SlottedOne))]


class Plain:
    pass


class Unhashable:
    __hash__ = None


class Child(Unhashable):
    pass


class HashableChild(Unhashable):
    def __hash__(self):
        return 1


class Late:
    pass


def kinds(x):
    return [abc.__name__ for abc in (
        cabc.Hashable, cabc.Sized, cabc.Iterable, cabc.Container,
        cabc.Collection, cabc.Callable, cabc.Iterator, cabc.Reversible)
        if isinstance(x, abc)]


r['a plain object'] = kinds(Plain())
r['__hash__ = None'] = [kinds(x) for x in (Unhashable(), Child(), HashableChild())]
r['built-ins'] = [kinds(x) for x in (1, 'a', [], (), {}, set(), len, iter([]), int)]
r['object itself'] = kinds(object())
Late.__len__ = lambda self: 0
Late.__iter__ = lambda self: iter(())


class Later(Late):
    __contains__ = None


r['its subclass'] = kinds(Later())
Later.__contains__ = lambda self, x: False


class Last(Later):
    pass


r['a subclass after another change'] = kinds(Last())


@cabc.Sized.register
class Registered:
    pass


r['registered'] = (isinstance(Registered(), cabc.Sized), isinstance(Plain(), cabc.Sized))

EXPECTED = {
    'none yet':
        [],
    'one':
        ['One'],
    'two':
        ['One', 'Two'],
    'of a subclass':
        ['Three'],
    'a second base':
        True,
    'a built-in':
        (True, False, True),
    'int, str and float':
        [['bool', 'MyInt'], ['MyStr'], ['MyFloat']],
    'not a subclass':
        (False, False, False),
    'object':
        [True, False, False, False],
    'a class that dataclass replaced':
        [[True], [True], [True]],
    'a plain object':
        ['Hashable'],
    '__hash__ = None':
        [[], [], ['Hashable']],
    'built-ins':
        [['Hashable'], ['Hashable', 'Sized', 'Iterable', 'Container', 'Collection', 'Reversible'], ['Sized', 'Iterable', 'Container', 'Collection', 'Reversible'], ['Hashable', 'Sized', 'Iterable', 'Container', 'Collection', 'Reversible'], ['Sized', 'Iterable', 'Container', 'Collection', 'Reversible'], ['Sized', 'Iterable', 'Container', 'Collection'], ['Hashable', 'Callable'], ['Hashable', 'Iterable', 'Iterator'], ['Hashable', 'Callable']],
    'object itself':
        ['Hashable'],
    'its subclass':
        ['Hashable', 'Sized', 'Iterable'],
    'a subclass after another change':
        ['Hashable', 'Sized', 'Iterable', 'Container', 'Collection'],
    'registered':
        (True, False),
}


def mismatches():
    return ['%s: got %r, CPython has %r' % (k, r.get(k), EXPECTED[k])
            for k in EXPECTED if r.get(k) != EXPECTED[k]]


if __name__ == '__main__':
    for k in EXPECTED:
        if r.get(k) == EXPECTED[k]:
            print('OK  ', k)
        else:
            print('FAIL', k, 'got', repr(r.get(k)), 'want', repr(EXPECTED[k]))
