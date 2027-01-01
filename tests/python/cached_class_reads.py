"""A method read off a class means what Python means by it, however often it has
been read before (#2809).

Grail remembers what ``Base.m'' came to.  Each check reads a name three times,
changes something, and reads it again.
"""

import abc
import dataclasses
import enum
import gc
import weakref

RESULTS = {}
EXPECTED = {}


def check(name, op, expected):
    try:
        got = op()
    except Exception as e:
        got = (type(e).__name__, str(e))
    RESULTS[name] = got
    EXPECTED[name] = expected


def make():
    class Base:
        def __init__(self, a=0):
            self.a = a
        def m(self):
            return 'Base.m'
        def d(self, x=1):
            return ('Base.d', x)
        def __len__(self):
            return 7
    class Mid(Base):
        pass
    class Sub(Mid):
        def own(self):
            return 'Sub.own'
    return Base, Mid, Sub


def reads(cls, obj):
    """What the class's methods answer, called through the class."""
    return cls.m(obj), cls.d(obj), cls.d(obj, 2), cls.__len__(obj)


OLD = ('Base.m', ('Base.d', 1), ('Base.d', 2), 7)
NEW = ('new m', ('new d', 1), ('new d', 2), 8)


def put(where):
    where.m = lambda self: 'new m'
    where.d = lambda self, x=1: ('new d', x)
    where.__len__ = lambda self: 8


def after(change):
    base, mid, sub = make()
    o = sub()
    warm = [[reads(c, o) for c in (base, mid, sub)] for _ in range(3)]
    change(base, mid, sub)
    return warm == [[OLD] * 3] * 3, [reads(c, o) for c in (base, mid, sub)]


check('unchanged', lambda: after(lambda b, m, s: None), (True, [OLD, OLD, OLD]))
check('stored_on_base', lambda: after(lambda b, m, s: put(b)), (True, [NEW, NEW, NEW]))
check('stored_on_mid', lambda: after(lambda b, m, s: put(m)), (True, [OLD, NEW, NEW]))
check('stored_on_sub', lambda: after(lambda b, m, s: put(s)), (True, [OLD, OLD, NEW]))


def put_and_drop(where):
    put(where)
    del where.m, where.d, where.__len__


check('dropped_from_mid', lambda: after(lambda b, m, s: put_and_drop(m)), (True, [OLD, OLD, OLD]))


def one_function():
    base, mid, sub = make()
    f = base.m
    same = [c.m is f for c in (base, mid, sub) for _ in range(3)]
    return all(same), base.__init__ is sub.__init__, base.__dict__['m'] is base.m


check('one_function', one_function, (True, True, True))


def captured_before():
    base, mid, sub = make()
    for _ in range(3):
        old = sub.m
    base.m = lambda self: 'later'
    return old(sub()), sub.m(sub()), old is sub.m


check('captured_before', captured_before, ('Base.m', 'later', False))


def deleted():
    base, mid, sub = make()
    o = sub()
    for _ in range(3):
        sub.m(o)
    del base.m
    return sub.m


check('deleted', deleted, ('AttributeError', "type object 'Sub' has no attribute 'm'"))


def init_chain():
    log = []
    class A:
        def __init__(self, v):
            log.append(('A', v))
    class B(A):
        def __init__(self, v):
            A.__init__(self, v)
            log.append(('B', v))
    for i in range(3):
        B(i)
    first = A.__init__
    def patched(self, v):
        log.append(('patched', v))
    A.__init__ = patched
    B(3)
    A.__init__ = first
    B(4)
    return log


check('init_chain', init_chain, [
    ('A', 0), ('B', 0), ('A', 1), ('B', 1), ('A', 2), ('B', 2),
    ('patched', 3), ('B', 3), ('A', 4), ('B', 4)])


def value_then_method():
    class A:
        x = 1
    class B(A):
        pass
    got = [B.x for _ in range(3)]
    B.x = lambda self: 'method'
    got.append(B.x(None))
    del B.x
    got.append(B.x)
    A.x = 2
    got.append(B.x)
    return got


check('value_then_method', value_then_method, [1, 1, 1, 'method', 1, 2])


def method_then_value():
    base, mid, sub = make()
    for _ in range(3):
        sub.m
    mid.m = 5
    return sub.m, base.m(sub())


check('method_then_value', method_then_value, (5, 'Base.m'))


def counter():
    class C:
        n = 0
        def up(self):
            C.n += 1
    c = C()
    for _ in range(5):
        C.up(c)
    return C.n


check('counter', counter, 5)


def borrowed():
    """A function of another class, held under its own name."""
    class A:
        def m(self):
            return 'A.m'
    class B(A):
        m = A.m
    class C(A):
        def m(self):
            return 'C.m'
    got = [B.m(B()) for _ in range(3)]
    B.m = C.m
    got.append(B.m(B()))
    A.m = lambda self: 'new'
    got.append(B.m(B()))
    del B.m
    got.append(B.m(B()))
    return got


check('borrowed', borrowed, ['A.m', 'A.m', 'A.m', 'C.m', 'C.m', 'new'])


def descriptor():
    """A descriptor that answers the base's own function, until it does not."""
    class A:
        def m(self):
            return 'A.m'
    class Turns:
        count = 0
        def __get__(self, obj, owner):
            Turns.count += 1
            return A.m if Turns.count < 4 else Turns.count
    class B(A):
        m = Turns()
    return [B.m is A.m for _ in range(3)], B.m, B.m


check('descriptor', descriptor, ([True, True, True], 4, 5))


def kinds():
    class C:
        @staticmethod
        def s(*a):
            return ('s', a)
        @classmethod
        def c(cls, *a):
            return (cls.__name__, a)
        @property
        def p(self):
            return 'p'
    class D(C):
        pass
    got = []
    for _ in range(3):
        got.append((D.s(1), D.c(1), C.c(1), type(D.p).__name__))
    return got == [got[0]] * 3, got[0]


check('kinds', kinds, (True, (('s', (1,)), ('D', (1,)), ('C', (1,)), 'property')))


def becomes_kind():
    base, mid, sub = make()
    o = sub()
    for _ in range(3):
        sub.m(o)
    mid.m = staticmethod(lambda *a: ('static', len(a)))
    one = sub.m(o)
    mid.m = classmethod(lambda c, *a: (c.__name__, len(a)))
    two = sub.m(o)
    mid.m = property(lambda self: 'value')
    return one, two, type(sub.m).__name__, o.m


check('becomes_kind', becomes_kind, (('static', 1), ('Sub', 1), 'property', 'value'))


def bases_changed():
    class X:
        def m(self):
            return 'X'
    class Y:
        def m(self):
            return 'Y'
    class P(X):
        pass
    class Q(P):
        pass
    got = [Q.m(Q()) for _ in range(3)]
    P.__bases__ = (Y,)
    return got, Q.m(Q()), P.m(P())


check('bases_changed', bases_changed, (['X'] * 3, 'Y', 'Y'))


def two_bases():
    class X:
        def m(self):
            return 'X'
        def n(self):
            return 'Xn'
    class Y:
        def n(self):
            return 'Yn'
        def o(self):
            return 'Yo'
    class Z(X, Y):
        pass
    z = Z()
    got = [(Z.m(z), Z.n(z), Z.o(z)) for _ in range(3)]
    Y.o = lambda self: 'new o'
    Y.n = lambda self: 'new n'
    return got[2], (Z.m(z), Z.n(z), Z.o(z)), Z.m is X.m


check('two_bases', two_bases, (('X', 'Xn', 'Yo'), ('X', 'Xn', 'new o'), True))


def while_building():
    """Reads made before the class statement has finished."""
    seen = []
    class Root:
        def m(self):
            return 'Root.m'
        def __init_subclass__(cls):
            for _ in range(3):
                seen.append(cls.m(None))
            cls.m = lambda self: 'from hook'
            seen.append(cls.m(None))
    def deco(cls):
        for _ in range(3):
            seen.append(cls.m(None))
        cls.m = lambda self: 'from decorator'
        return cls
    class Named:
        def __set_name__(self, owner, name):
            seen.append(owner.k(None))
            setattr(owner, name, lambda self: 'named')
    @deco
    class Leaf(Root):
        def m(self):
            return 'Leaf.m'
        def k(self):
            return 'Leaf.k'
        q = Named()
    return seen, Leaf.m(None), Leaf.q(None), Leaf.k(None)


check('while_building', while_building, (
    ['Leaf.k', 'Leaf.m', 'Leaf.m', 'Leaf.m', 'from hook', 'from hook', 'from hook', 'from hook'],
    'from decorator', 'named', 'Leaf.k'))


def metaclass_building():
    seen = []
    class Meta(type):
        def __new__(mcls, name, bases, ns):
            cls = super().__new__(mcls, name, bases, ns)
            for _ in range(3):
                seen.append(cls.m(None))
            return cls
        def __init__(cls, name, bases, ns):
            super().__init__(name, bases, ns)
            if name == 'B':
                cls.m = lambda self: 'from init'
    class A(metaclass=Meta):
        def m(self):
            return 'A.m'
    class B(A):
        pass
    return seen, A.m(None), B.m(None)


check('metaclass_building', metaclass_building, (['A.m'] * 6, 'A.m', 'from init'))


def metaclass_members():
    class Meta(type):
        def both(cls):
            return 'Meta.both'
        def only(cls):
            return 'Meta.only ' + cls.__name__
    class C(metaclass=Meta):
        def both(self):
            return 'C.both'
    got = [(C.both(None), C.only()) for _ in range(3)]
    Meta.both = property(lambda cls: 'Meta property')
    got.append((C.both, C.only()))
    del Meta.both
    got.append((C.both(None), C.only()))
    return got


check('metaclass_members', metaclass_members, [
    ('C.both', 'Meta.only C'), ('C.both', 'Meta.only C'), ('C.both', 'Meta.only C'),
    ('Meta property', 'Meta.only C'), ('C.both', 'Meta.only C')])


def another_metaclass():
    class M1(type):
        pass
    class M2(M1):
        @property
        def m(cls):
            return 'M2 property'
    class C(metaclass=M1):
        def m(self):
            return 'C.m'
    got = [C.m(None) for _ in range(3)]
    C.__class__ = M2
    return got, C.m


check('another_metaclass', another_metaclass, (['C.m'] * 3, 'M2 property'))


def metaclass_getattr():
    class Other:
        def m(self):
            return 'Other.m'
    class Meta(type):
        calls = 0
        def __getattr__(cls, name):
            Meta.calls += 1
            return Other.m
    class C(metaclass=Meta):
        pass
    got = [C.m(None) for _ in range(3)]
    return got, Meta.calls


check('metaclass_getattr', metaclass_getattr, (['Other.m'] * 3, 3))


def metaclass_getattribute():
    """Every read goes to it, after the reads of other classes as before."""
    log = []
    class Plain:
        def m(self):
            return 'Plain.m'
    warm = [Plain.m(None) for _ in range(3)]
    class Meta(type):
        def __getattribute__(cls, name):
            log.append(name)
            return super().__getattribute__(name)
    class C(metaclass=Meta):
        def m(self):
            return 'C.m'
    log.clear()
    return warm, [C.m(None) for _ in range(3)], log, [Plain.m(None) for _ in range(3)]


check('metaclass_getattribute', metaclass_getattribute,
      (['Plain.m'] * 3, ['C.m'] * 3, ['m'] * 3, ['Plain.m'] * 3))


def metaclass_data_descriptor():
    """Put on a metaclass after the reads of its classes, and given another
    answer each time."""
    class Meta(type):
        pass
    class C(metaclass=Meta):
        def m(self):
            return 'C.m'
        def n(self):
            return 'C.n'
    class Data:
        count = 0
        def __get__(self, obj, owner):
            Data.count += 1
            return C.__dict__['n'] if Data.count < 3 else Data.count
        def __set__(self, obj, value):
            raise AttributeError(obj)
    got = [(C.m(None), C.n(None)) for _ in range(3)]
    Meta.m = Meta.n = Data()
    return got, C.n(None), C.n(None), C.n, C.m


check('metaclass_data_descriptor', metaclass_data_descriptor,
      ([('C.m', 'C.n')] * 3, 'C.n', 'C.n', 3, 4))


def metaclass_hook_answers_the_def():
    """A hook that answers the class's own def, until it does not."""
    class Meta(type):
        count = 0
        def __getattribute__(cls, name):
            if name != 'm':
                return super().__getattribute__(name)
            Meta.count += 1
            return super().__getattribute__('m') if Meta.count < 4 else Meta.count
    class C(metaclass=Meta):
        def m(self):
            return 'C.m'
    return [C.m(None) for _ in range(3)], C.m, C.m


check('metaclass_hook_answers_the_def', metaclass_hook_answers_the_def, (['C.m'] * 3, 4, 5))


def abstract():
    class A(abc.ABC):
        @abc.abstractmethod
        def m(self):
            return 'A.m'
        def n(self):
            return 'A.n'
    class B(A):
        def m(self):
            return 'B+' + A.m(self)
    b = B()
    got = [(b.m(), B.m(b), A.n(b), A.m.__isabstractmethod__,
            getattr(B.m, '__isabstractmethod__', False)) for _ in range(3)]
    return got == [got[0]] * 3, got[0]


check('abstract', abstract, (True, ('B+A.m', 'B+A.m', 'A.n', True, False)))


def property_from_a_base():
    """ABCMeta reads each name of a class it is making."""
    class A(metaclass=abc.ABCMeta):
        @property
        @abc.abstractmethod
        def p(self):
            return 3
        @p.setter
        @abc.abstractmethod
        def p(self, v):
            pass
    class B(A):
        @A.p.getter
        def p(self):
            return super().p
    class C(B):
        @B.p.setter
        def p(self, v):
            pass
    return [type(c.p).__name__ for c in (A, B, C)], C().p


check('property_from_a_base', property_from_a_base, (['property'] * 3, 3))


def classes_are_freed():
    class A:
        def m(self):
            return 'A.m'
    def child():
        class B(A):
            def n(self):
                return 'B.n'
        for _ in range(3):
            B.m(None), B.n(None), B.__name__
        return weakref.ref(B)
    ref = child()
    gc.collect()
    return ref(), A.__subclasses__()


check('classes_are_freed', classes_are_freed, (None, []))


def native_subclass():
    class L(list):
        def append(self, x):
            list.append(self, x * 2)
    class N(L):
        def append(self, x):
            L.append(self, x + 1)
    n = N()
    for i in range(3):
        n.append(i)
    L.append = lambda self, x: list.append(self, 'new')
    n.append(9)
    return list(n), L.insert is list.insert, N.pop(n)


check('native_subclass', native_subclass, ([2, 4, 6, 'new'], True, 'new'))


def dunders():
    class C:
        def __eq__(self, o):
            return 'eq'
        def __enter__(self):
            return 'enter'
        def __exit__(self, *a):
            return len(a)
        def __call__(self, x):
            return ('call', x)
    c = C()
    got = [(C.__eq__(c, 1), C.__enter__(c), C.__exit__(c, 1, 2, 3), C.__call__(c, 4),
            C.__ne__ is object.__ne__, C.__init__ is object.__init__) for _ in range(3)]
    C.__enter__ = lambda self: 'new'
    return got == [got[0]] * 3, got[0], C.__enter__(c)


check('dunders', dunders, (True, ('eq', 'enter', 3, ('call', 4), True, True), 'new'))


def slots():
    class A:
        def m(self):
            return 'A.m'
    class B(A):
        __slots__ = ('m',)
    return [(A.m(None), type(B.m).__name__) for _ in range(3)]


check('slots', slots, [('A.m', 'member_descriptor')] * 3)


def library_classes():
    @dataclasses.dataclass
    class D:
        a: int = 1
        def m(self):
            return self.a
    class E(enum.Enum):
        ONE = 1
        def m(self):
            return self.name
    return ([(D.m(D(3)), D.__repr__(D(2))[-6:], E.m(E.ONE), E.ONE.value) for _ in range(3)][2],
            E.m is E.__dict__['m'])


check('library_classes', library_classes, ((3, 'D(a=2)'[-6:], 'ONE', 1), True))


def same_name():
    """One class of a name after another, each with its own method."""
    got = []
    for i in range(4):
        class C:
            def m(self, i=i):
                return i
        got.append((C.m(None), C.m(None)))
    return got


check('same_name', same_name, [(i, i) for i in range(4)])


def instance_and_class():
    """Both of one name, turn about."""
    base, mid, sub = make()
    o = sub()
    got = [(o.m(), sub.m(o), o.d(3), sub.d(o, 3)) for _ in range(3)]
    o.m = lambda: 'own'
    got.append((o.m(), sub.m(o), o.d(3), sub.d(o, 3)))
    return got


check('instance_and_class', instance_and_class,
      [('Base.m', 'Base.m', ('Base.d', 3), ('Base.d', 3))] * 3
      + [('own', 'Base.m', ('Base.d', 3), ('Base.d', 3))])


def by_string():
    base, mid, sub = make()
    got = [getattr(sub, 'm')(sub()) for _ in range(3)]
    setattr(mid, 'm', lambda self: 'set')
    got.append(getattr(sub, 'm')(sub()))
    delattr(mid, 'm')
    got.append(getattr(sub, 'm')(sub()))
    return got, hasattr(sub, 'nope'), hasattr(sub, 'nope'), getattr(sub, 'nope', 3)


check('by_string', by_string, (['Base.m'] * 3 + ['set', 'Base.m'], False, False, 3))


def wrong_arguments():
    base, mid, sub = make()
    out = []
    for call in (lambda: sub.own(), lambda: sub.own(sub(), 1), lambda: sub.nope(1)):
        for _ in range(2):
            try:
                out.append(call())
            except Exception as e:
                last = type(e).__name__, str(e).replace('make.<locals>.', '')
        out.append(last)
    return out


check('wrong_arguments', wrong_arguments, [
    ('TypeError', "Sub.own() missing 1 required positional argument: 'self'"),
    ('TypeError', 'Sub.own() takes 1 positional argument but 2 were given'),
    ('AttributeError', "type object 'Sub' has no attribute 'nope'")])


# A @classmethod or @staticmethod read off its class is remembered too.

def make_side():
    class Base:
        @classmethod
        def c(cls):
            return ('Base.c', cls.__name__)
        @classmethod
        def d(cls, x=1):
            return ('Base.d', cls.__name__, x)
        @staticmethod
        def s():
            return 'Base.s'
    class Mid(Base):
        pass
    class Sub(Mid):
        pass
    return Base, Mid, Sub


def side_reads(cls):
    """Calls without arguments and with keywords, and a call of the value."""
    f, g = cls.c, cls.s
    return cls.c(), cls.d(), cls.d(x=2), cls.s(), f(), g()


def side_old(name):
    c = ('Base.c', name)
    return c, ('Base.d', name, 1), ('Base.d', name, 2), 'Base.s', c, 'Base.s'


def side_new(name):
    c = ('new c', name)
    return c, ('new d', name, 1), ('new d', name, 2), 'new s', c, 'new s'


def put_side(where):
    where.c = classmethod(lambda cls: ('new c', cls.__name__))
    where.d = classmethod(lambda cls, x=1: ('new d', cls.__name__, x))
    where.s = staticmethod(lambda: 'new s')


def after_side(change):
    classes = make_side()
    warm = [[side_reads(c) for c in classes] for _ in range(3)]
    change(*classes)
    return (warm == [[side_old(c.__name__) for c in classes]] * 3,
            [side_reads(c) for c in classes])


O, N = side_old, side_new
check('side_unchanged', lambda: after_side(lambda b, m, s: None),
      (True, [O('Base'), O('Mid'), O('Sub')]))
check('side_stored_on_base', lambda: after_side(lambda b, m, s: put_side(b)),
      (True, [N('Base'), N('Mid'), N('Sub')]))
check('side_stored_on_mid', lambda: after_side(lambda b, m, s: put_side(m)),
      (True, [O('Base'), N('Mid'), N('Sub')]))
check('side_stored_on_sub', lambda: after_side(lambda b, m, s: put_side(s)),
      (True, [O('Base'), O('Mid'), N('Sub')]))


def put_and_drop_side(where):
    put_side(where)
    side_reads(where)
    del where.c, where.d, where.s


check('side_dropped_from_mid', lambda: after_side(lambda b, m, s: put_and_drop_side(m)),
      (True, [O('Base'), O('Mid'), O('Sub')]))


def side_becomes():
    """Other things stored under the name of a classmethod."""
    base, mid, sub = make_side()
    got = [sub.c() for _ in range(3)]
    mid.c = 5
    got.append(sub.c)
    mid.c = lambda *a: ('function', len(a))
    got.append(sub.c())
    got.append(sub().c())
    mid.c = staticmethod(lambda *a: ('static', len(a)))
    got.append(sub.c())
    mid.c = property(lambda self: 'value')
    got.append(type(sub.c).__name__)
    del mid.c
    got.append(sub.c())
    del base.c
    got.append(hasattr(sub, 'c'))
    return got


check('side_becomes', side_becomes, [('Base.c', 'Sub')] * 3 + [
    5, ('function', 0), ('function', 1), ('static', 0), 'property', ('Base.c', 'Sub'), False])


def side_captured():
    """What was read before a store goes on meaning what it meant."""
    base, mid, sub = make_side()
    for _ in range(3):
        c, s = sub.c, sub.s
    put_side(base)
    return c(), s(), sub.c(), sub.s()


check('side_captured', side_captured, (('Base.c', 'Sub'), 'Base.s', ('new c', 'Sub'), 'new s'))


def side_overridden():
    class A:
        @classmethod
        def make(cls):
            return ['A', cls.__name__]
    class B(A):
        @classmethod
        def make(cls):
            return ['B'] + super().make()
    class C(B):
        def make(self):
            return 'instance'
    class D(C):
        pass
    got = [(A.make(), B.make(), type(C.make).__name__, D().make()) for _ in range(3)]
    return got == [got[0]] * 3, got[0]


check('side_overridden', side_overridden,
      (True, (['A', 'A'], ['B', 'A', 'B'], 'function', 'instance')))


def side_two_bases():
    class X:
        @classmethod
        def c(cls):
            return 'X.c', cls.__name__
    class Y:
        @classmethod
        def c(cls):
            return 'Y.c', cls.__name__
        @classmethod
        def k(cls):
            return 'Y.k', cls.__name__
    class Z(X, Y):
        pass
    got = [(Z.c(), Z.k()) for _ in range(3)]
    Y.k = classmethod(lambda cls: ('new k', cls.__name__))
    Y.c = classmethod(lambda cls: ('new c', cls.__name__))
    return got[2], Z.c(), Z.k(), Y.c()


check('side_two_bases', side_two_bases, (
    (('X.c', 'Z'), ('Y.k', 'Z')), ('X.c', 'Z'), ('new k', 'Z'), ('new c', 'Y')))


def side_bases_changed():
    class X:
        @classmethod
        def c(cls):
            return 'X'
    class Y:
        @classmethod
        def c(cls):
            return 'Y'
    class P(X):
        pass
    class Q(P):
        pass
    got = [Q.c() for _ in range(3)]
    P.__bases__ = (Y,)
    return got, Q.c(), P.c()


check('side_bases_changed', side_bases_changed, (['X'] * 3, 'Y', 'Y'))


def side_metaclass():
    """A metaclass's own method gives way to the class's; its property does not."""
    class Meta(type):
        def c(cls):
            return 'Meta.c'
        def only(cls):
            return 'Meta.only', cls.__name__
    class C(metaclass=Meta):
        @classmethod
        def c(cls):
            return 'C.c'
    class D(C):
        pass
    got = [(D.c(), D.only()) for _ in range(3)]
    Meta.c = property(lambda cls: 'Meta property')
    got.append((D.c, D.only()))
    del Meta.c
    got.append((D.c(), D.only()))
    return got


check('side_metaclass', side_metaclass, [('C.c', ('Meta.only', 'D'))] * 3 + [
    ('Meta property', ('Meta.only', 'D')), ('C.c', ('Meta.only', 'D'))])


def side_metaclass_getattribute():
    log = []
    class Meta(type):
        def __getattribute__(cls, name):
            log.append(name)
            return super().__getattribute__(name)
    class C(metaclass=Meta):
        @classmethod
        def c(cls):
            return 'C.c'
    log.clear()
    got = [C.c() for _ in range(3)]
    return got, log


check('side_metaclass_getattribute', side_metaclass_getattribute, (['C.c'] * 3, ['c'] * 3))


def side_another_metaclass():
    class M1(type):
        pass
    class M2(M1):
        @property
        def c(cls):
            return 'M2 property'
    class C(metaclass=M1):
        @classmethod
        def c(cls):
            return 'C.c'
    got = [C.c() for _ in range(3)]
    C.__class__ = M2
    return got, C.c


check('side_another_metaclass', side_another_metaclass, (['C.c'] * 3, 'M2 property'))


def side_while_building():
    """Calls made before the class statement has finished."""
    seen = []
    class Root:
        @classmethod
        def c(cls):
            return 'Root.c'
        def __init_subclass__(cls):
            for _ in range(3):
                seen.append(cls.c())
            cls.c = classmethod(lambda cls: 'from hook')
            seen.append(cls.c())
    class Named:
        def __set_name__(self, owner, name):
            seen.append(owner.c())
            setattr(owner, name, classmethod(lambda cls: 'named'))
    class Leaf(Root):
        @classmethod
        def c(cls):
            return 'Leaf.c'
        q = Named()
    return seen, Leaf.c(), Leaf.q(), Root.c()


check('side_while_building', side_while_building, (
    ['Leaf.c', 'Leaf.c', 'Leaf.c', 'Leaf.c', 'from hook'], 'from hook', 'named', 'Root.c'))


def side_decorated():
    """A decorator above or below @classmethod, and a descriptor of its own."""
    def deco(f):
        def inner(*a):
            return ('deco', f(*a))
        return inner
    class Turns:
        count = 0
        def __get__(self, obj, owner):
            Turns.count += 1
            return A.c if Turns.count < 4 else Turns.count
    class A:
        @classmethod
        @deco
        def below(cls):
            return cls.__name__
        @classmethod
        def c(cls):
            return 'A.c'
        alias = c
    class B(A):
        c = Turns()
    got = [(B.below(), B.alias()) for _ in range(3)]
    return got, [B.c() for _ in range(3)], B.c, B.c


check('side_decorated', side_decorated,
      ([(('deco', 'B'), 'A.c')] * 3, ['A.c'] * 3, 4, 5))


def side_library_classes():
    class E(enum.Enum):
        ONE = 1
        @classmethod
        def first(cls):
            return cls(1).name
        @staticmethod
        def fixed():
            return 'fixed'
    class A(abc.ABC):
        @classmethod
        @abc.abstractmethod
        def make(cls):
            return cls.__name__
    class B(A):
        @classmethod
        def make(cls):
            return 'B+' + super().make()
    @dataclasses.dataclass
    class D:
        a: int = 1
        @classmethod
        def two(cls):
            return cls(a=2)
    class L(list):
        @classmethod
        def pair(cls):
            return cls((1, 2))
    class M(dict):
        @classmethod
        def fromkeys(cls, keys=(), value=None):
            return 'M.fromkeys', len(keys)
    got = [(E.first(), E.fixed(), A.make(), B.make(), D.two().a, type(L.pair()).__name__,
            len(L.pair()), M.fromkeys(), M.fromkeys(keys='ab')) for _ in range(3)]
    return got == [got[0]] * 3, got[0]


check('side_library_classes', side_library_classes, (True, (
    'ONE', 'fixed', 'A', 'B+B', 2, 'L', 2, ('M.fromkeys', 0), ('M.fromkeys', 2))))


def side_classes_are_freed():
    class A:
        @classmethod
        def c(cls):
            return cls.__name__
    def child():
        class B(A):
            @staticmethod
            def s():
                return 's'
        for _ in range(3):
            B.c(), B.s(), B.c
        return weakref.ref(B)
    ref = child()
    gc.collect()
    return ref(), A.__subclasses__()


check('side_classes_are_freed', side_classes_are_freed, (None, []))


def side_wrong_arguments():
    base, mid, sub = make_side()
    out = []
    for call in (lambda: sub.c(1), lambda: sub.d(y=1), lambda: sub.s(1), lambda: sub.s(x=1)):
        for _ in range(3):
            try:
                out.append(call())
            except TypeError as e:
                last = str(e).replace('make_side.<locals>.', '')
        out.append(last)
    return out


check('side_wrong_arguments', side_wrong_arguments, [
    'Base.c() takes 1 positional argument but 2 were given',
    "Base.d() got an unexpected keyword argument 'y'",
    'Base.s() takes 0 positional arguments but 1 was given',
    "Base.s() got an unexpected keyword argument 'x'"])


def mismatches():
    return ['%s: %r, not %r' % (k, RESULTS[k], EXPECTED[k])
            for k in RESULTS if RESULTS[k] != EXPECTED[k]]


if __name__ == '__main__':
    for k in RESULTS:
        if RESULTS[k] == EXPECTED[k]:
            print('OK', k)
        else:
            print('FAIL', k, RESULTS[k], 'not', EXPECTED[k])
