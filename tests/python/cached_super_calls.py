"""``super().m()'' means what Python means by it, however often it has run
before (#2809).

Grail remembers what a super() call found, for the class it starts from and the
receiver's class.  Each check runs a call three times, changes something, and
runs it again.
"""

import abc
import functools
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
    class Top:
        def m(self):
            return 'Top.m'
        def d(self, x=1, *, k=0):
            return ('Top.d', x, k)
        def v(self, *args, **kw):
            return ('Top.v', args, kw)
    class Base(Top):
        pass
    class Sub(Base):
        def m(self):
            return 'Sub>' + super().m()
        def d(self, x=1, *, k=0):
            return super().d(), super().d(x), super().d(x, k=k), super().d(k=k)
        def v(self, *args, **kw):
            return super().v(*args, **kw)
    class Leaf(Sub):
        pass
    return Top, Base, Sub, Leaf


def calls(o):
    return o.m(), o.d(5, k=6), o.v(1, 2, a=3), o.v()


OLD = ('Sub>Top.m', (('Top.d', 1, 0), ('Top.d', 5, 0), ('Top.d', 5, 6), ('Top.d', 1, 6)),
       ('Top.v', (1, 2), {'a': 3}), ('Top.v', (), {}))
NEW = ('Sub>new m', (('new d', 1, 0), ('new d', 5, 0), ('new d', 5, 6), ('new d', 1, 6)),
       ('new v', (1, 2), {'a': 3}), ('new v', (), {}))


def put(where):
    where.m = lambda self: 'new m'
    where.d = lambda self, x=1, *, k=0: ('new d', x, k)
    where.v = lambda self, *args, **kw: ('new v', args, kw)


def put_defs(where):
    def m(self):
        return 'new m'
    def d(self, x=1, *, k=0):
        return ('new d', x, k)
    def v(self, *args, **kw):
        return ('new v', args, kw)
    where.m, where.d, where.v = m, d, v


def after(change):
    classes = make()
    o, leaf = classes[2](), classes[3]()
    warm = [(calls(o), calls(leaf)) for _ in range(3)]
    change(*classes, o)
    return warm == [(OLD, OLD)] * 3, calls(o), calls(leaf)


check('unchanged', lambda: after(lambda t, b, s, l, o: None), (True, OLD, OLD))
check('stored_on_top', lambda: after(lambda t, b, s, l, o: put(t)), (True, NEW, NEW))
check('stored_on_base', lambda: after(lambda t, b, s, l, o: put(b)), (True, NEW, NEW))
check('def_on_top', lambda: after(lambda t, b, s, l, o: put_defs(t)), (True, NEW, NEW))
check('def_on_base', lambda: after(lambda t, b, s, l, o: put_defs(b)), (True, NEW, NEW))


def dropped(t, b, s, l, o):
    put(b)
    del b.m, b.d, b.v


check('dropped_from_base', lambda: after(dropped), (True, OLD, OLD))


def own_is_not_asked():
    """A value on the instance is not what super() finds."""
    top, base, sub, leaf = make()
    o = sub()
    got = [o.m() for _ in range(3)]
    o.m = lambda: 'own'
    got.append(o.m())
    got.append(sub.m(o))
    return got


check('own_is_not_asked', own_is_not_asked, ['Sub>Top.m'] * 3 + ['own', 'Sub>Top.m'])


def deleted():
    top, base, sub, leaf = make()
    o = sub()
    for _ in range(3):
        o.m()
    del top.m
    return o.m()


check('deleted', deleted, ('AttributeError', "'super' object has no attribute 'm'"))


def bases_changed():
    class X:
        def m(self):
            return 'X'
    class Y:
        def m(self):
            return 'Y'
    class P(X):
        def m(self):
            return 'P>' + super().m()
    class Q(P):
        pass
    got = [Q().m() for _ in range(3)]
    P.__bases__ = (Y,)
    return got, Q().m(), P().m()


check('bases_changed', bases_changed, (['P>X'] * 3, 'P>Y', 'P>Y'))


def diamond():
    """One super() call finds another class for each receiver's."""
    class A:
        def m(self):
            return ['A']
    class B(A):
        def m(self):
            return ['B'] + super().m()
    class C(A):
        def m(self):
            return ['C'] + super().m()
    class D(B, C):
        def m(self):
            return ['D'] + super().m()
    class E(C, B):
        pass
    got = [[''.join(k().m()) for k in (A, B, C, D, E)] for _ in range(3)]
    C.m = lambda self: ['new']
    got.append([''.join(k().m()) for k in (A, B, C, D, E)])
    return got


check('diamond', diamond, [['A', 'BA', 'CA', 'DBCA', 'CBA']] * 3
      + [['A', 'BA', 'new', 'DBnew', 'new']])


def init_and_new():
    log = []
    class A:
        def __new__(cls, *args):
            log.append(('new', cls.__name__, args))
            return super().__new__(cls)
        def __init__(self, v):
            self.v = v
    class B(A):
        def __init__(self, v):
            super().__init__(v + 1)
    got = [B(i).v for i in range(3)]
    A.__init__ = lambda self, v: setattr(self, 'v', 'patched')
    got.append(B(9).v)
    return got, log


check('init_and_new', init_and_new, (
    [1, 2, 3, 'patched'], [('new', 'B', (i,)) for i in (0, 1, 2, 9)]))


def class_methods():
    class A:
        @classmethod
        def c(cls):
            return 'A.c ' + cls.__name__
        @staticmethod
        def s(x):
            return ('A.s', x)
    class B(A):
        @classmethod
        def c(cls):
            return 'B>' + super().c()
        def both(self):
            return super().c(), super().s(1)
    class C(B):
        pass
    got = [(B.c(), C.c(), C().c(), C().both()) for _ in range(3)]
    A.c = classmethod(lambda cls: 'new c ' + cls.__name__)
    A.s = staticmethod(lambda x: ('new s', x))
    return got == [got[0]] * 3, got[0], (B.c(), C.c(), C().c(), C().both())


check('class_methods', class_methods, (
    True, ('B>A.c B', 'B>A.c C', 'B>A.c C', ('A.c C', ('A.s', 1))),
    ('B>new c B', 'B>new c C', 'B>new c C', ('new c C', ('new s', 1)))))


def class_and_instance():
    """A metaclass's super(), on a class, beside that class's instances'."""
    class M0(type):
        def m(cls):
            return 'M0 ' + cls.__name__
    class M(M0):
        def m(cls):
            return 'M>' + super().m()
    class A:
        def m(self):
            return 'A'
    class B(A, metaclass=M):
        pass
    class C(B):
        def n(self):
            return super().m()
    return [(type(C).m(C), type(B).m(B), C().n()) for _ in range(3)]


check('class_and_instance', class_and_instance, [('M>M0 C', 'M>M0 B', 'A')] * 3)


def properties():
    class A:
        @property
        def p(self):
            return 'A.p'
        q = 5
    class B(A):
        @property
        def p(self):
            return 'B>' + super().p
        def r(self):
            return super().q
    b = B()
    got = [(b.p, b.r()) for _ in range(3)]
    A.p = property(lambda self: 'new p')
    A.q = 6
    got.append((b.p, b.r()))
    A.p = 'value'
    got.append((b.p, b.r()))
    return got


check('properties', properties, [('B>A.p', 5)] * 3 + [('B>new p', 6), ('B>value', 6)])


def method_becomes_a_value():
    class A:
        def m(self):
            return 'A.m'
    class B(A):
        def m(self):
            return super().m
    b = B()
    got = [b.m()() for _ in range(3)]
    A.m = 7
    got.append(b.m())
    A.m = property(lambda self: 'from property')
    got.append(b.m())
    return got


check('method_becomes_a_value', method_becomes_a_value, ['A.m'] * 3 + [7, 'from property'])


def decorated():
    def twice(f):
        @functools.wraps(f)
        def g(self, *a):
            return f(self, *a), f(self, *a)
        return g
    class A:
        @twice
        def m(self, x):
            return x
    class B(A):
        def m(self, x):
            return super().m(x)
    return [B().m(i) for i in range(3)]


check('decorated', decorated, [(0, 0), (1, 1), (2, 2)])


def native_bases():
    class L(list):
        def append(self, x):
            super().append(x * 2)
        def __len__(self):
            return super().__len__() + 100
    class D(dict):
        def __getitem__(self, k):
            return super().__getitem__(k) + 1
        def update(self, *a, **kw):
            return super().update(*a, **kw)
    n, d = L(), D(a=1)
    for i in range(4):
        n.append(i)
        d.update({i: i}, b=i)
    return list(n), len(n), d['a'], d[3], d['b']


check('native_bases', native_bases, ([0, 2, 4, 6], 104, 2, 4, 4))


def exceptions():
    class E(ValueError):
        def __init__(self, a, b):
            super().__init__(a)
            self.b = b
        def __str__(self):
            return super().__str__() + '/' + str(self.b)
    return [str(E('x', i)) for i in range(3)], E('y', 1).args


check('exceptions', exceptions, (['x/0', 'x/1', 'x/2'], ('y',)))


def abstract_and_hooks():
    log = []
    class A(abc.ABC):
        def __init_subclass__(cls, **kw):
            log.append((cls.__name__, kw))
            super().__init_subclass__()
        @abc.abstractmethod
        def m(self):
            return 'A.m'
    class B(A, tag=1):
        def __init_subclass__(cls, **kw):
            super().__init_subclass__(**kw)
        def m(self):
            return 'B>' + super().m()
    class C(B, tag=2):
        pass
    class D(C, tag=3):
        pass
    return log, [D().m() for _ in range(3)]


check('abstract_and_hooks', abstract_and_hooks, (
    [('B', {'tag': 1}), ('C', {'tag': 2}), ('D', {'tag': 3})], ['B>A.m'] * 3))


def explicit():
    top, base, sub, leaf = make()
    o = leaf()
    got = [(super(leaf, o).m(), super(sub, o).m()) for _ in range(3)]
    top.m = lambda self: 'new'
    got.append((super(leaf, o).m(), super(sub, o).m()))
    return got


check('explicit', explicit, [('Sub>Top.m', 'Top.m')] * 3
      + [('Sub>new', 'new')])


def reflection():
    class A:
        def m(self):
            return 1
    class B(A):
        def get(self):
            return super().m
    b = B()
    got = []
    for _ in range(3):
        f = b.get()
        got.append((f.__self__ is b, f == b.m, hasattr(super(B, b), 'nope')))
    return got


check('reflection', reflection, [(True, True, False)] * 3)


def receivers_are_freed():
    top, base, sub, leaf = make()
    def use():
        o = sub()
        for _ in range(3):
            o.m(), o.d()
        return weakref.ref(o)
    first = use()
    gc.collect()
    def classes():
        a, b, c, d = make()
        for _ in range(3):
            c().m(), d().m()
        return weakref.ref(c), weakref.ref(d)
    refs = classes()
    gc.collect()
    return first(), [r() for r in refs]


check('receivers_are_freed', receivers_are_freed, (None, [None, None]))


def wrong_count():
    class A:
        def m(self):
            return 1
    class B(A):
        def m(self, *a):
            return super().m(*a)
    b = B()
    got = [b.m(), b.m()]
    for _ in range(2):
        try:
            b.m(1)
        except TypeError as e:
            got.append(type(e).__name__)
    got.append(b.m())
    return got


check('wrong_count', wrong_count, [1, 1, 'TypeError', 'TypeError', 1])


def mismatches():
    return ['%s: %r, not %r' % (k, RESULTS[k], EXPECTED[k])
            for k in RESULTS if RESULTS[k] != EXPECTED[k]]


if __name__ == '__main__':
    for k in RESULTS:
        if RESULTS[k] == EXPECTED[k]:
            print('OK', k)
        else:
            print('FAIL', k, RESULTS[k], 'not', EXPECTED[k])
