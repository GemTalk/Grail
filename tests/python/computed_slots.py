"""A __slots__ the compiler cannot read lays out slots all the same (#2722).

``__slots__ = names``, a call, a comprehension, a sum: CPython reads the value
when the class statement runs.  Grail read only literals, so any other class got
no slots, and its instances had a __dict__ and took any attribute.
"""

import copy
import pickle
import weakref

names = ('a', 'b')
RESULTS = []


def check(name, got, expected):
    RESULTS.append((name, got, expected))


def outcome(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


def shape(cls, *slots):
    """What an instance keeps, what it refuses, and what the class shows."""
    return outcome(lambda: _shape(cls, *slots))


def _shape(cls, *slots):
    o = cls()
    for i, s in enumerate(slots):
        setattr(o, s, i)
    try:
        o.zz = 1
        extra = 'took zz'
    except AttributeError:
        extra = 'refused zz'
    return (hasattr(o, '__dict__'), extra, [getattr(o, s) for s in slots],
            [type(cls.__dict__.get(s)).__name__ for s in slots])


STRICT = (False, 'refused zz', [0, 1], ['member_descriptor'] * 2)
OPEN = (True, 'took zz', [0, 1], ['member_descriptor'] * 2)


class Name:
    __slots__ = names


class Call:
    __slots__ = tuple(['a', 'b'])


class Comp:
    __slots__ = [n for n in names]


class Gen:
    __slots__ = (n for n in names)


class Sum:
    __slots__ = ('a',) + ('b',)


class Partly:
    __slots__ = ('a', names[1])


class Splat:
    __slots__ = ('a', *names[1:])


class SplatNothing:
    __slots__ = ('a', 'b', *())


class DictName:
    __slots__ = dict(a='the a', b='the b')


class DictSplat:
    __slots__ = {'a': 'the a', **{'b': None}}


class Annotated:
    __slots__: tuple = names


for cls in (Name, Call, Comp, Gen, Sum, Partly, Splat, SplatNothing, DictName, DictSplat, Annotated):
    check(cls.__name__, shape(cls, 'a', 'b'), STRICT)


# type() with the same values.
check('type(): a name', shape(type('T', (), {'__slots__': names}), 'a', 'b'), STRICT)
check('type(): a generator',
      shape(type('T', (), {'__slots__': (n for n in names)}), 'a', 'b'), STRICT)


# Empty, one string, and __dict__ / __weakref__ among the names.
nothing = ()
one = 'word'
with_dict = ('a', 'b', '__dict__')
with_weakref = ('a', 'b', '__weakref__')


class Empty:
    __slots__ = nothing


class One:
    __slots__ = one


class WithDict:
    __slots__ = with_dict


class WithWeakref:
    __slots__ = with_weakref


check('empty', shape(Empty), (False, 'refused zz', [], []))
check('one string', shape(One, 'word'), (False, 'refused zz', [0], ['member_descriptor']))
check('with __dict__', shape(WithDict, 'a', 'b'), OPEN)
o = WithDict()
o.a, o.x = 1, 2
check('__dict__ leaves the slots out', o.__dict__, {'x': 2})
check('with __weakref__', shape(WithWeakref, 'a', 'b'), STRICT)
for cls in (Name, WithWeakref):
    check('weak reference to ' + cls.__name__,
          outcome(lambda: weakref.ref(cls()) is not None),
          True if cls is WithWeakref
          else "TypeError: cannot create weak reference to 'Name' object")


# The value itself stays the class attribute.
check('Name.__slots__', Name.__slots__ is names, True)
check('Comp.__slots__', Comp.__slots__, ['a', 'b'])
check('the generator is spent', list(Gen.__slots__), [])


# Private names are mangled.
private = ('__p', '_q')


class Private:
    __slots__ = private

    def __init__(self):
        self.__p = 1
        self._q = 2

    def total(self):
        return self.__p + self._q


check('private: works', Private().total(), 3)
check('private: mangled', '_Private__p' in Private.__dict__, True)
check('private: not under its own name', '__p' in Private.__dict__, False)
T = type('T', (), {'__slots__': private})
check('type(): private', ('_T__p' in T.__dict__, '__p' in T.__dict__), (True, False))


# Unset, deleted, and in methods, properties and defaults.
class Methods:
    """Uses its slots from the inside."""
    __slots__ = names
    limit = 10

    def __init__(self, a=5):
        self.a = a

    @property
    def twice(self):
        return self.a * 2

    def bad(self):
        self.c = 1


# An unset slot's error names the class in full, except in __main__.
MODULE = '' if __name__ == '__main__' else __name__ + '.'

m = Methods()
check('method read', (m.a, m.twice, m.limit), (5, 10, 10))
check('unset slot', outcome(lambda: m.b),
      f"AttributeError: '{MODULE}Methods' object has no attribute 'b'")
check('store in a method',
      str(outcome(m.bad)).startswith("AttributeError: 'Methods' object has no attribute 'c'"), True)
m.b = 1
del m.b
check('deleted slot', hasattr(m, 'b'), False)
check('unbound descriptor', outcome(lambda: Methods.a.__get__(m)), 5)
check('vars()', outcome(lambda: vars(m)),
      'TypeError: vars() argument must have __dict__ attribute')


# Inheritance: under it, over it, and with a plain class.
class Below(Name):
    __slots__ = [c for c in 'cd']


class Plain(Name):
    pass


class Base:
    def __init__(self):
        self.b = 'base'


class OverPlain(Base):
    __slots__ = tuple('a')


class Literal(Name):
    __slots__ = ('c',)


check('slots under slots', shape(Below, 'a', 'b', 'c', 'd'),
      (False, 'refused zz', [0, 1, 2, 3], [
          'NoneType', 'NoneType', 'member_descriptor', 'member_descriptor']))
check('plain under slots', shape(Plain, 'a', 'b'),
      (True, 'took zz', [0, 1], ['NoneType', 'NoneType']))
check('literal under computed', shape(Literal, 'a', 'c')[:3], (False, 'refused zz', [0, 1]))
p = OverPlain()
p.a = 1
check('over a plain class', (p.a, p.b, p.__dict__), (1, 'base', {'b': 'base'}))


class Mixed(Name, Base):
    __slots__ = nothing


check('with a plain second base', hasattr(Mixed(), '__dict__'), True)


# Over a built-in, in a function, and under a metaclass.
class MyList(list):
    __slots__ = names


x = MyList([1, 2])
x.a = 7
check('over list', (list(x), x.a, hasattr(x, '__dict__')), ([1, 2], 7, False))


def build(slots):
    class Local:
        __slots__ = slots

        def __init__(self, *values):
            for n, v in zip(self.__slots__, values):
                setattr(self, n, v)
    return Local


A, B = build(['a', 'b']), build(['b', 'c', 'a'])
check('built twice: first', shape(A, 'a', 'b'), STRICT)
check('built twice: second', shape(B, 'a', 'c'), STRICT)
u, v = A(1, 2), B(3, 4, 5)
check('built twice: values', (u.a, u.b, v.a, v.b, v.c), (1, 2, 5, 3, 4))


class Meta(type):
    def __new__(mcls, name, bases, ns):
        return super().__new__(mcls, name, bases, ns)


class WithMeta(metaclass=Meta):
    __slots__ = names


check('under a metaclass', shape(WithMeta, 'a', 'b'), STRICT)


# copy and pickle see slots.
n = Name()
n.a, n.b = 1, [2]
c = copy.copy(n)
check('copy', (c.a, c.b is n.b), (1, True))
check('state', n.__getstate__(), (None, {'a': 1, 'b': [2]}))
d = outcome(lambda: pickle.loads(pickle.dumps(n)))
check('pickle', outcome(lambda: (d.a, d.b)), (1, [2]))


# What CPython refuses.
def refuse(slots, **ns):
    if 'a' in ns:
        class C:
            a = 1
            __slots__ = slots
    else:
        class C:
            __slots__ = slots
    return 'accepted'


check('not strings', outcome(lambda: refuse([1])),
      "TypeError: __slots__ items must be strings, not 'int'")
check('not an identifier', outcome(lambda: refuse(['a b'])),
      'TypeError: __slots__ must be identifiers')
check('not iterable', outcome(lambda: refuse(5)), "TypeError: 'int' object is not iterable")
check('conflict', outcome(lambda: refuse(names, a=1)),
      "ValueError: 'a' in __slots__ conflicts with class variable")
check('__dict__ twice', outcome(lambda: refuse(['__dict__', '__dict__'])),
      'TypeError: __dict__ slot disallowed: we already got one')


def mismatches():
    return [r for r in RESULTS if r[1] != r[2]]


if __name__ == '__main__':
    for name, got, expected in RESULTS:
        ok = got == expected
        print('OK  ' if ok else 'FAIL', name, '' if ok else (got, expected))
