"""A class's __dict__ order, and an enum's hooks bound as values.

#3031: a class's __dict__ lists its names in CPython's order in three more
shapes -- a class type() built (the namespace's order), __annotate_func__
(after the body's names, before __static_attributes__), and an enum (its
members after everything else the class statement bound).

#3035: an enum body's __new__, __init__, _missing_ and _generate_next_value_
bound as VALUES -- not defs -- are found and used as CPython uses them, and a
dunder or sunder name may be bound twice in an enum body.

Every expectation was measured against CPython 3.14.
"""

from enum import Enum, IntEnum, auto

RESULTS = {}


def check(name, fn, want):
    try:
        got = fn()
    except Exception as e:
        got = type(e).__name__ + ': ' + str(e)[:150]
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


# --- #3031: __dict__ order ----------------------------------------------------

def type_order():
    T = type('T', (), {'b': 1, 'a': 2, 'c': 3, 'zz': 4, 'd': 5})
    return [k for k in vars(T) if not k.startswith('__')]

check('type(): the namespace order', type_order, ['b', 'a', 'c', 'zz', 'd'])


def type_order_full():
    T = type('T', (), {'q': 1, '__doc__': 'D', 'p': 2})
    return list(vars(T))

check('type(): a __doc__ in the namespace, then what type() adds',
      type_order_full,
      ['q', '__doc__', 'p', '__module__', '__dict__', '__weakref__'])


def type_order_many():
    names = ['k%d' % ((i * 7) % 23) for i in range(23)]
    T = type('T', (), dict.fromkeys(names, 0))
    return [k for k in vars(T) if not k.startswith('__')] == names

check('type(): 23 keys keep their order', type_order_many, True)


def annotate_func():
    class B:
        x: int = 1
        def f(self): pass
    return list(vars(B))

check('__annotate_func__ after the body', annotate_func,
      ['__module__', '__firstlineno__', 'x', 'f', '__annotate_func__',
       '__static_attributes__', '__dict__', '__weakref__', '__doc__'])


def annotate_func_doc():
    class B:
        """doc"""
        y = 2
        x: int
    return list(vars(B))

check('__annotate_func__ in a class with a docstring', annotate_func_doc,
      ['__module__', '__firstlineno__', '__doc__', 'y', '__annotate_func__',
       '__static_attributes__', '__dict__', '__weakref__'])


def enum_order():
    class Color(Enum):
        RED = 1
        GREEN = 2
        def m(self): pass
        BLUE = 3
        ALIAS = 1
    return [k for k in vars(Color) if k in ('RED', 'GREEN', 'BLUE', 'ALIAS', 'm')]

check("an enum's members after its methods", enum_order,
      ['m', 'RED', 'GREEN', 'BLUE', 'ALIAS'])


def int_enum_order():
    class N(IntEnum):
        ONE = 1
        def half(self): return self / 2
        TWO = 2
    return [k for k in vars(N) if k in ('ONE', 'TWO', 'half')]

check("an int enum's members after its methods", int_enum_order,
      ['half', 'ONE', 'TWO'])


# --- #3035: hooks bound as values ---------------------------------------------

def mknew():
    def __new__(cls, value, period):
        obj = object.__new__(cls)
        obj._value_ = value
        obj.period = period
        return obj
    return __new__


def new_value():
    class T(Enum):
        __new__ = mknew()
        d0 = 0, 'day'
        d1 = 1, 'week'
    return T.d0.period, T.d1.value, T(1) is T.d1

check('__new__ bound as a value', new_value, ('day', 1, True))


def new_static():
    class T(Enum):
        __new__ = staticmethod(mknew())
        d0 = 0, 'day'
    return T.d0.period, T.d0.value

check('__new__ bound as a staticmethod', new_static, ('day', 0))


def new_int_value():
    def newf(cls, value, label):
        obj = int.__new__(cls, value)
        obj._value_ = value
        obj.label = label
        return obj

    class T(IntEnum):
        __new__ = newf
        a = 1, 'one'
    return T.a.label, T.a + 1, T(1) is T.a

check('an int enum __new__ bound as a value', new_int_value, ('one', 2, True))


def new_inherited():
    class Base(Enum):
        __new__ = mknew()

    class T(Base):
        d0 = 0, 'day'
    return T.d0.period

check('a value __new__ an enum base bound', new_inherited, 'day')


def new_rebound():
    class Q(Enum):
        def __new__(cls, value, period):
            obj = object.__new__(cls)
            obj._value_ = value
            obj.period = period
            return obj
        _n = __new__
        del __new__
        __new__ = _n
        del _n
        d0 = 0, 'day'
    return Q.d0.period

check('a def __new__ deleted and bound again', new_rebound, 'day')


def init_value():
    def initf(self, *a):
        self.got = a

    class I(Enum):
        __init__ = initf
        a = 1, 2
    return I.a.got

check('__init__ bound as a value', init_value, (1, 2))


def missing_classmethod_of_def():
    class R(Enum):
        def _missing_(cls, v):
            return cls.d0
        _missing_ = classmethod(_missing_)
        d0 = 1
    return R(99) is R.d0

check('_missing_ = classmethod(_missing_)', missing_classmethod_of_def, True)


def missing_rebound():
    class P(Enum):
        @classmethod
        def _missing_(cls, v):
            return cls.d0
        _m = _missing_
        del _missing_
        _missing_ = _m
        del _m
        d0 = 1
    return P(99) is P.d0

check('a _missing_ deleted and bound again', missing_rebound, True)


def missing_none():
    class R(Enum):
        _missing_ = classmethod(lambda cls, v: None)
        d0 = 1
    try:
        R(99)
    except ValueError:
        return 'ValueError'

check('a value _missing_ answering None', missing_none, 'ValueError')


def missing_inherited():
    class Base(Enum):
        _missing_ = classmethod(lambda cls, v: cls(1))

    class R(Base):
        d0 = 1
    return R(99) is R.d0

check('a value _missing_ an enum base bound', missing_inherited, True)


def gnv_value():
    def g(name, start, count, last):
        return name.lower()

    class A(Enum):
        _generate_next_value_ = g
        X = auto()
        Y = auto()
    return A.X.value, A.Y.value, type(A.__dict__['_generate_next_value_']).__name__

check('_generate_next_value_ bound as a function', gnv_value,
      ('x', 'y', 'staticmethod'))


def gnv_static():
    def g(name, start, count, last):
        return name.lower() + '!'

    class A(Enum):
        _generate_next_value_ = staticmethod(g)
        X = auto()
    return A.X.value

check('_generate_next_value_ bound as a staticmethod', gnv_static, 'x!')


def hooks_beside_locals():
    class H(Enum):
        def __new__(cls, value, period):
            obj = object.__new__(cls)
            obj._value_ = value
            obj.period = period
            return obj
        def __init__(self, *a):
            self.inited = a
        @classmethod
        def _missing_(cls, v):
            return cls.d0
        def __str__(self):
            return 'S' + self.name
        def _generate_next_value_(name, start, count, last):
            return (name, start)
        d0 = 0, 'day'
        locals()
    return H.d0.period, H.d0.inited, H(99) is H.d0, str(H.d0)

check('hook defs in a body that reads locals()', hooks_beside_locals,
      ('day', (0, 'day'), True, 'Sd0'))


def gnv_beside_vars():
    class A(Enum):
        def _generate_next_value_(name, start, count, last):
            return name.lower() + str(count)
        X = auto()
        Y = auto()
        vars()
    return A.X.value, A.Y.value

check('a _generate_next_value_ def in a body that reads vars()',
      gnv_beside_vars, ('x0', 'y1'))


def gnv_def_inherited_twice():
    class Base(Enum):
        @staticmethod
        def _generate_next_value_(name, start, count, last):
            return count * 10

    class Mid(Base):
        pass

    class Leaf(Mid):
        a = auto()
        b = auto()
    return Leaf.a.value, Leaf.b.value

check('a gnv def two enum classes up', gnv_def_inherited_twice, (0, 10))


def dataclass_mixin_repr():
    from dataclasses import dataclass

    @dataclass
    class Mixin:
        size: str
        legs: int

    class Creature(Mixin, Enum):
        DOG = ('medium', 4)
    return repr(Creature.DOG)

check("a dataclass mixin's __repr__ is not the enum's own",
      dataclass_mixin_repr, "<Creature.DOG: size='medium', legs=4>")


def member_twice():
    class D(Enum):
        a = 1
        a = 2

check('a member bound twice is still refused', member_twice,
      "TypeError: 'a' already defined as 1")


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)
