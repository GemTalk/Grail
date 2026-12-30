"""A class body that deletes its own ``def`` through a delete the compiler
cannot see (#2840).

    class I:
        def f(self): ...
        exec('del f')            # the exec runs with the class namespace

    class K:
        def f(self): ...
        ns = locals()
        del ns['f']

    class L:
        def f(self): ...
        locals().pop('f')

CPython leaves none of the three with an ``f``.  Grail compiled each def to a
method of the class, which no namespace entry held, so each delete raised
NameError.  A body that calls locals(), vars(), eval() or exec() in its own
scope now binds every top-level def as a value, which such a delete takes
back.  The rest of the file checks that those defs still behave as methods:
aliases, super() and __class__, decorators, dunders, closures, enums.

Every expectation was measured against CPython 3.14.
"""

from enum import Enum
from datetime import timedelta

RESULTS = {}


def check(name, fn, want):
    try:
        got = fn()
    except Exception as e:
        got = type(e).__name__ + ': ' + str(e)[:150]
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def own(cls):
    """The names a class body left in the class, without the dunders."""
    return sorted(k for k in vars(cls) if not k.startswith('__'))


# --- the three shapes of #2840, and vars() and eval() -----------------------

class ByExec:
    def f(self):
        return 1
    def g(self):
        return 'g'
    exec('del f')

check('exec: del f, the class keeps g', lambda: (own(ByExec), ByExec().g()),
      (['g'], 'g'))


def by_held_locals():
    class K:
        def f(self):
            return 1
        ns = locals()
        del ns['f']
    return own(K)

check('locals: a held mapping deletes f', by_held_locals, ['ns'])


def by_pop():
    class L:
        def f(self):
            return 1
        popped = locals().pop('f')
    return own(L), L.popped(None)

check('locals: pop takes f and answers it', by_pop, (['popped'], 1))


def by_vars():
    class V:
        def f(self):
            return 1
        def g(self):
            return 2
        vars().pop('f')
        del vars()['g']
    return own(V)

check('vars: pop and del', by_vars, [])


def by_eval():
    class E:
        def f(self):
            return 1
        eval("locals().pop('f')")
    return own(E)

check('eval: locals().pop inside it', by_eval, [])


def private_name():
    class Pv:
        def __p(self):
            return 'p'
        exec('del _Pv__p')
    return own(Pv)

check('exec: a private name, by its mangled key', private_name, [])


def in_a_method():
    class Host:
        def build(self):
            class Loc:
                def f(self):
                    return 'f'
                def g(self):
                    return 'g'
                exec('del f')
            return own(Loc), Loc().g()
    return Host().build()

check('exec: a class built by a method', in_a_method, (['g'], 'g'))


# --- what a def of such a body still is -------------------------------------

def alias():
    class A:
        def f(self):
            return 'f'
        g = f
        h = f
        exec('del f')
        locals().pop('h')
    return own(A), A().g(), A.g.__name__, A.g.__qualname__

check('alias: one kept before the delete holds the function', alias,
      (['g'], 'f', 'f', 'alias.<locals>.A.f'))


class Base:
    def who(self):
        return 'base'


def zero_arg_super():
    class D(Base):
        def who(self):
            return 'D+' + super().who()
        def cls(self):
            return __class__.__name__
        def tmp(self):
            return 0
        exec('del tmp')
    return D().who(), D().cls(), own(D)

check('super() and __class__ in a def of such a body', zero_arg_super,
      ('D+base', 'D', ['cls', 'who']))


def deco(fn):
    def w(*a):
        return ('w', fn(*a))
    return w


def decorated():
    class P:
        @staticmethod
        def s():
            return 's'
        @classmethod
        def c(cls):
            return cls.__name__
        @property
        def p(self):
            return 'p'
        @deco
        def d(self):
            return 'd'
        @staticmethod
        def gone():
            return 0
        locals().pop('gone')
    return (P.s(), P().s(), P.c(), P().c(), P().p, P().d(),
            type(P.__dict__['s']).__name__, type(P.__dict__['c']).__name__,
            own(P))

check('decorated defs, and a deleted @staticmethod', decorated,
      ('s', 's', 'P', 'P', 'p', ('w', 'd'), 'staticmethod', 'classmethod',
       ['c', 'd', 'p', 's']))


def nested():
    class Outer:
        class Inner:
            def f(self):
                return 'in'
            exec('del f')
            def g(self):
                return 'g'
        class Gone:
            pass
        exec('del Gone')
        def h(self):
            return self.Inner().g()
    return own(Outer.Inner), Outer().h(), own(Outer), Outer.Inner.__qualname__

check('a nested class, and exec deleting one', nested,
      (['g'], 'g', ['Inner', 'h'], 'nested.<locals>.Outer.Inner'))


def outer_sees_locals():
    class O:
        locals()
        class Inner:
            def f(self):
                return 'f'
        def m(self):
            return 'm'
    return O.Inner().f(), O().m(), O.m.__qualname__

check('a plain class nested in such a body', outer_sees_locals,
      ('f', 'm', 'outer_sees_locals.<locals>.O.m'))


def dunders():
    class Q:
        x = 1
        def f(self):
            return self.x
        def __init__(self, v=3):
            self.v = v
        def __eq__(self, o):
            return isinstance(o, Q) and o.v == self.v
        __hash__ = None
        def __repr__(self):
            return 'Q(%r)' % self.v
        def __len__(self):
            return 7
        def __getitem__(self, i):
            if i >= 3:
                raise IndexError
            return i * 2
        def fact(self, n):
            return 1 if n <= 1 else n * self.fact(n - 1)
        snap = sorted(locals())
    return (Q().f(), Q(4).v, Q(4) == Q(4), repr(Q(5)), len(Q()), list(Q()),
            Q().fact(5), [k for k in Q.snap if not k.startswith('__')])

check('dunders, recursion and the locals() snapshot', dunders,
      (1, 4, True, 'Q(5)', 7, [0, 2, 4], 120, ['f', 'fact', 'x']))


def closure():
    z = 10

    class C:
        def f(self):
            return z
        def g(self):
            return [z + i for i in range(2)]
        exec('pass')
    return C().f(), C().g()

check('a def reading the enclosing function', closure, (10, [10, 11]))


def redefine():
    class R:
        def f(self):
            return 1
        exec('del f')
        def f(self):
            return 2
        exec('def g(self): return 3')
    return R().f(), R().g()

check('a def after the delete, and one exec defines', redefine, (2, 3))


def generators_and_hooks():
    class G:
        def gen(self):
            yield 1
            yield 2
        async def co(self):
            return 5
        def __init_subclass__(cls, **kw):
            cls.sub = True
        def __class_getitem__(cls, item):
            return ('cg', item)
        locals()

    class H(G):
        pass
    c = G().co()
    try:
        c.send(None)
    except StopIteration as e:
        r = e.value
    return list(G().gen()), r, H.sub, G[int]

check('a generator, a coroutine and implicit classmethods',
      generators_and_hooks, ([1, 2], 5, True, ('cg', int)))


def slots():
    class Sl:
        __slots__ = ('a',)
        def __init__(self):
            self.a = 4
        def get(self):
            return self.a
        vars()
    return Sl().get()

check('__slots__', slots, 4)


def order():
    class O:
        a = 1
        def f(self):
            pass
        b = 2
        def g(self):
            pass
        locals()
    return [k for k in O.__dict__ if not k.startswith('__')]

check('__dict__ keeps source order', order, ['a', 'f', 'b', 'g'])


def enum_new():
    # test_enum's test_ignore: __new__ in a body that reads vars()
    class Period(timedelta, Enum):
        def __new__(cls, value, period):
            obj = timedelta.__new__(cls, value)
            obj._value_ = value
            obj.period = period
            return obj
        _ignore_ = 'Period i'
        Period = vars()
        for i in range(3):
            Period['day_%d' % i] = i, 'day'
    return [(p.name, p.value, p.period) for p in Period]

check('enum: __new__ beside vars()', enum_new,
      [('day_0', 0, 'day'), ('day_1', 1, 'day'), ('day_2', 2, 'day')])


def enum_members_by_vars():
    class Foo(Enum):
        vars().update({'FOO_CAT': 'aloof', 'FOO_HORSE': 'big'})
        def upper(self):
            return self.value.upper()
    return [m.name for m in Foo], Foo.FOO_HORSE.upper()

check('enum: members added through vars(), a method beside them',
      enum_members_by_vars, (['FOO_CAT', 'FOO_HORSE'], 'BIG'))


def enum_hooks():
    # dunder and sunder defs are values here, which the enum machinery finds
    from enum import auto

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
        d0 = 0, 'day'
        locals()

    class A(Enum):
        def _generate_next_value_(name, start, count, last_values):
            return name.lower()
        X = auto()
        vars()
    return H.d0.period, H.d0.inited, H(99) is H.d0, str(H.d0), A.X.value

check('enum: __new__, __init__, _missing_, __str__, _generate_next_value_',
      enum_hooks, ('day', (0, 'day'), True, 'Sd0', 'x'))


def dunder_deletes():
    # a dunder def is a value too, which such a delete takes back (#3035)
    class C:
        def __init__(self):
            self.x = 1
        def __repr__(self):
            return 'C!'
        def __len__(self):
            return 3
        exec('del __init__')
        locals().pop('__repr__')
    c = C()
    return (hasattr(c, 'x'), '__init__' in C.__dict__, '__repr__' in C.__dict__,
            repr(c).startswith('<'), len(c))

check('dunder defs a delete takes back', dunder_deletes,
      (False, False, False, True, 3))


def dunder_protocols():
    # a def __eq__ bound as a value still clears __hash__, and a def
    # __set_name__ bound as a value still runs
    class E:
        def __eq__(self, o):
            return True
        vars()

    class D:
        def __set_name__(self, owner, name):
            self.name = name
        def __get__(self, inst, owner=None):
            return 'got ' + self.name
        locals()

    class C:
        a = D()
    return E.__hash__ is None, E() == 1, C().a

check('__eq__ and __set_name__ defs bound as values', dunder_protocols,
      (True, True, 'got a'))


# --- bodies this does not reach ---------------------------------------------

def method_locals_only():
    class Mo:
        def f(self):
            return sorted(locals())
        def g(self):
            return 1
    return Mo().f(), Mo().g()

check('a method calling locals() is not the body', method_locals_only,
      (['self'], 1))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)
