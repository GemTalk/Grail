"""``Cls.m(x, 1)'', and a classmethod or staticmethod called on an instance, go on
meaning what the name means now (#3999).

Grail remembers what such a call came to the last time.  Each check calls first,
changes something, and calls again; the calls are made from a function the class
is passed to, as from another module.
"""

import gc

RESULTS = {}


def check(name, op, expected):
    try:
        got = op()
    except Exception as e:
        got = type(e).__name__, str(e)
    RESULTS[name] = True if got == expected else got


def on_class(K, o): return K.m(o, 1)
def on_class_two(K, o): return K.m(o, 1, 2)
def on_class_kw(K, o): return K.m(o, a=1)
def class_side(o): return o.c(1), o.s(1)
def class_side_two(o): return o.c(1, 2), o.s(1, 2)
def class_side_kw(o): return o.c(a=1), o.s(a=1)


def fresh():
    class A:
        def m(self, a, b='-'): return 'A.m', a, b
        @classmethod
        def c(cls, a, b='-'): return cls.__name__, a, b
        @staticmethod
        def s(a, b='-'): return 'A.s', a, b

    class B(A):
        pass
    return A, B


def warm(A, B):
    for K in (A, B, A, B):
        on_class(K, K()), class_side(K())


WAS = ('A.m', 1, '-')


def plain():
    A, B = fresh()
    return [(on_class(K, K()), class_side(K())) for K in (A, B, A, B, A)]


check('plain', plain, [
    (WAS, ((n, 1, '-'), ('A.s', 1, '-'))) for n in 'ABABA'])


def shapes():
    A, B = fresh()
    warm(A, B)
    return (on_class_two(A, B()), on_class_kw(B, B()), on_class(A, 5),
            class_side_two(B()), class_side_kw(B()), class_side(A()))


check('shapes', shapes, (
    ('A.m', 1, 2), WAS, WAS, (('B', 1, 2), ('A.s', 1, 2)),
    (('B', 1, '-'), ('A.s', 1, '-')), (('A', 1, '-'), ('A.s', 1, '-'))))


def after(change):
    """What a call on A, on B and through a B comes to, before and after."""
    A, B = fresh()
    warm(A, B)
    o = B()
    change(A, B, o)
    r = []
    for op in (lambda: on_class(A, A()), lambda: on_class(B, o), lambda: class_side(o),
               lambda: class_side(A())):
        for _ in range(2):
            try:
                r.append(op())
            except Exception as e:
                r.append((type(e).__name__, str(e)))
    return r


def twice(*a): return [x for x in a for _ in range(2)]


NEW = lambda *a: ('new', len(a))
SIDE = lambda n: ((n, 1, '-'), ('A.s', 1, '-'))

check('store_on_the_class', lambda: after(lambda A, B, o: setattr(A, 'm', NEW)),
      twice(('new', 2), ('new', 2), SIDE('B'), SIDE('A')))
check('store_on_the_subclass', lambda: after(lambda A, B, o: setattr(B, 'm', NEW)),
      twice(WAS, ('new', 2), SIDE('B'), SIDE('A')))
check('store_a_classmethod', lambda: after(lambda A, B, o: setattr(A, 'c', classmethod(NEW))),
      twice(WAS, WAS, (('new', 2), SIDE('B')[1]), (('new', 2), SIDE('B')[1])))
check('store_a_function_over_a_classmethod', lambda: after(lambda A, B, o: setattr(B, 'c', NEW)),
      twice(WAS, WAS, (('new', 2), SIDE('B')[1]), SIDE('A')))
check('store_a_staticmethod', lambda: after(lambda A, B, o: setattr(B, 's', staticmethod(NEW))),
      twice(WAS, WAS, (SIDE('B')[0], ('new', 1)), SIDE('A')))


def on_instance(A, B, o): o.c = o.s = NEW


check('store_on_the_instance', lambda: after(on_instance),
      twice(WAS, WAS, (('new', 1), ('new', 1)), SIDE('A')))


def deleted(A, B, o): del A.m


check('deleted', lambda: after(deleted), twice(
    ('AttributeError', "type object 'A' has no attribute 'm'"),
    ('AttributeError', "type object 'B' has no attribute 'm'"), SIDE('B'), SIDE('A')))


class Other:
    def m(self, a): return 'Other.m', a
    @classmethod
    def c(cls, a): return 'Other.c', cls.__name__, a
    @staticmethod
    def s(a): return 'Other.s', a


def new_bases(A, B, o): B.__bases__ = (Other,)


check('new_bases', lambda: after(new_bases), twice(
    WAS, ('Other.m', 1), (('Other.c', 'B', 1), ('Other.s', 1)), SIDE('A')))
check('new_class_of_the_instance',
      lambda: after(lambda A, B, o: setattr(o, '__class__', A)),
      twice(WAS, WAS, SIDE('A'), SIDE('A')))


def put_back(A, B, o):
    was = A.__dict__['c']
    A.c = classmethod(NEW)
    class_side(o)
    A.c = was


check('put_back', lambda: after(put_back), twice(WAS, WAS, SIDE('B'), SIDE('A')))


def argument_changes_it():
    """Python loads the method before it evaluates the arguments."""
    A, B = fresh()
    warm(A, B)
    o = B()

    def change():
        A.m = A.c = A.s = NEW
        return 1
    def call(K): return K.m(o, change()), K.m(o, 1)
    first = call(A)
    A, B = fresh()
    warm(A, B)
    o = B()
    def call(o): return o.c(change()), o.c(1)
    return first, call(o)


check('argument_changes_it', argument_changes_it,
      ((WAS, ('new', 2)), (('B', 1, '-'), ('new', 2))))


def metaclass():
    class M(type):
        def m(cls, *a): return 'M.m', cls.__name__, a
        def only(cls, *a): return 'M.only', cls.__name__, a

    class K(metaclass=M):
        def m(self, a): return 'K.m', a

    class N(metaclass=M):
        pass
    def only(K): return K.only(1, 2)
    return [(on_class(K, K()), on_class(N, 7), only(K)) for _ in range(3)]


check('metaclass', metaclass,
      [(('K.m', 1), ('M.m', 'N', (7, 1)), ('M.only', 'K', (1, 2)))] * 3)


def metaclass_store():
    class M(type):
        pass

    class K(metaclass=M):
        def m(self, a): return 'K.m', a
    r = [on_class(K, K()) for _ in range(2)]
    M.m = property(lambda cls: NEW)
    return r, [on_class(K, K()) for _ in range(2)]


check('metaclass_store', metaclass_store, ([('K.m', 1)] * 2, [('new', 2)] * 2))


def slots_and_hooks():
    class S:
        __slots__ = ('x',)
        @classmethod
        def c(cls, a): return 'S.c', a
        @staticmethod
        def s(a): return 'S.s', a

    class G:
        @classmethod
        def c(cls, a): return 'G.c', a
        @staticmethod
        def s(a): return 'G.s', a
        def __getattribute__(self, name):
            return NEW if name == 'c' else object.__getattribute__(self, name)
    return [(class_side(S()), class_side(G())) for _ in range(3)]


check('slots_and_hooks', slots_and_hooks,
      [((('S.c', 1), ('S.s', 1)), (('new', 1), ('G.s', 1)))] * 3)


def super_in_a_classmethod():
    class A:
        @classmethod
        def c(cls, a): return 'A', cls.__name__, a

    class B(A):
        @classmethod
        def c(cls, a): return 'B', super().c(a)

    class C(B):
        pass
    def call(o): return o.c(1)
    return [call(K()) for K in (A, B, C, C, B, A)]


C_B = [('A', 'A', 1), ('B', ('A', 'B', 1)), ('B', ('A', 'C', 1))]
check('super_in_a_classmethod', super_in_a_classmethod, C_B + C_B[::-1])


def errors():
    """A call that does not fit says so, the first time and after."""
    A, B = fresh()
    o = B()
    r = []
    for op in (lambda K: K.m(), lambda K: K.m(o), lambda K: K.m(o, 1, 2, 3), lambda K: K.m(o, 1, z=2),
               lambda K: o.c(), lambda K: o.c(1, 2, 3), lambda K: o.s(), lambda K: o.s(1, z=2)):
        seen = []
        for _ in range(3):
            try:
                seen.append(op(A))
            except TypeError as e:
                seen.append(str(e).replace('errors.<locals>.', '').replace('fresh.<locals>.', ''))
            warm(A, B)
        r.append(seen[0] if seen.count(seen[0]) == 3 else seen)
    return r


check('errors', errors, [
    "A.m() missing 2 required positional arguments: 'self' and 'a'",
    "A.m() missing 1 required positional argument: 'a'",
    "A.m() takes from 2 to 3 positional arguments but 4 were given",
    "A.m() got an unexpected keyword argument 'z'",
    "A.c() missing 1 required positional argument: 'a'",
    "A.c() takes from 2 to 3 positional arguments but 4 were given",
    "A.s() missing 1 required positional argument: 'a'",
    "A.s() got an unexpected keyword argument 'z'"])


def traceback_names():
    import traceback

    class T:
        def m(self, a): return a.nope
        @classmethod
        def c(cls, a): return a.nope

    def by_class(K, o): return K.m(o, 1)
    def by_instance(o): return o.c(1)
    r = []
    for op in (lambda: by_class(T, T()), lambda: by_instance(T())) * 2:
        try:
            op()
        except AttributeError as e:
            r.append([f.name for f in traceback.extract_tb(e.__traceback__)][-2:])
    return r


check('traceback_names', traceback_names,
      [['by_class', 'm'], ['by_instance', 'c']] * 2)


def freed():
    """What is remembered does not keep the class."""
    import weakref
    A, B = fresh()
    warm(A, B)
    refs = weakref.ref(A), weakref.ref(B)
    del A, B
    for _ in range(3):
        gc.collect()
    return [r() is None for r in refs]


check('freed', freed, [True, True])


def handles():
    """A function read off a class, kept and called again and again."""
    class A:
        def __init__(self, x, y='y', *, z='z'): self.got = x, y, z
        def m(self): return 'm'
        def m1(self, a): return 'm1', a
        def m3(self, a, b, c): return 'm3', a, b, c
        def m4(self, a, b, c, d): return 'm4', a, b, c, d
        def v(self, *a, **k): return 'v', a, k

    class B(A):
        def __init__(self, x):
            A.__init__(self, x, z='B')
        def m1(self, a): return 'B', A.m1(self, a)
    o, r = B(1), []
    fs = A.m, A.m1, A.m3, A.m4, A.v
    for _ in range(3):
        m, m1, m3, m4, v = fs
        r.append((m(o), m1(o, 1), B.m1(o, 1), m3(o, 1, 2, 3), m4(o, 1, 2, 3, 4), v(o), v(o, 1),
                  v(o, 1, k=2), v(o, k=2), v(o, 1, 2, 3, 4, 5), m1(o, a=3), m1(5, 1), m1(None, 1),
                  m1(A, 1), B(2).got, A(1, 2, z=3).got, A(1).got))
    return r


check('handles', handles, [(
    'm', ('m1', 1), ('B', ('m1', 1)), ('m3', 1, 2, 3), ('m4', 1, 2, 3, 4), ('v', (), {}), ('v', (1,), {}),
    ('v', (1,), {'k': 2}), ('v', (), {'k': 2}), ('v', (1, 2, 3, 4, 5), {}), ('m1', 3), ('m1', 1), ('m1', 1),
    ('m1', 1), (2, 'y', 'B'), (1, 2, 3), (1, 'y', 'z'))] * 3)


def handle_after(change):
    A, B = fresh()
    f = A.m
    def call(f, o): return f(o, 1)
    r = [call(f, B()), call(f, B())]
    change(A, B)
    return r + [call(f, B()), call(f, A()), call(f, B()), on_class(A, B())]


check('handle_after_a_store', lambda: handle_after(lambda A, B: setattr(A, 'm', NEW)),
      [WAS] * 5 + [('new', 2)])
check('handle_after_new_bases', lambda: handle_after(lambda A, B: setattr(B, '__bases__', (Other,))),
      [WAS] * 6)
check('handle_after_a_store_on_an_instance', lambda: handle_after(
    lambda A, B: setattr(A(), 'm', NEW)), [WAS] * 6)
check('handle_with_other_defaults', lambda: handle_after(
    lambda A, B: setattr(A.m, '__defaults__', ('+',))), [WAS] * 2 + [('A.m', 1, '+')] * 4)


def class_handles():
    """A classmethod and a staticmethod read off a class, kept and called."""
    class A:
        n = 'A'
        @classmethod
        def c0(cls): return cls.n
        @classmethod
        def c(cls, a, b='-'): return cls.n, a, b
        @classmethod
        def v(cls, *a, **k): return cls.n, a, k
        @staticmethod
        def s(a): return 's', a

    class B(A):
        n = 'B'
    r = []
    hs = [(K.c0, K.c, K.v, K.s) for K in (A, B)]
    for turn in range(4):
        for c0, c, v, s in hs:
            r.append((c0(), c(1), c(1, 2), c(1, b=3), v(), v(1, 2, 3, 4), v(k=1), s(1), s(a=2)))
        if turn == 1:
            A.c0 = A.c = A.s = NEW
            A.n = 'A2'
    return r, A.c0(), B().c(1), A.c(1)


def class_rows(n): return (n, (n, 1, '-'), (n, 1, 2), (n, 1, 3), (n, (), {}), (n, (1, 2, 3, 4), {}),
                           (n, (), {'k': 1}), ('s', 1), ('s', 2))


check('class_handles', class_handles, (
    [class_rows(n) for n in ('A', 'B', 'A', 'B', 'A2', 'B', 'A2', 'B')],
    ('new', 0), ('new', 2), ('new', 1)))


def handle_errors():
    class A:
        def m1(self, a): return a
    f, o, r = A.m1, A(), []
    for _ in range(3):
        for args in ((), (o,), (o, 1, 2), (o, 1, 2, 3, 4)):
            try:
                r.append(f(*args))
            except TypeError as e:
                r.append(str(e).replace('handle_errors.<locals>.', ''))
        r.append(f(o, 1))
    return r


check('handle_errors', handle_errors, [
    "A.m1() missing 2 required positional arguments: 'self' and 'a'",
    "A.m1() missing 1 required positional argument: 'a'",
    'A.m1() takes 2 positional arguments but 3 were given',
    'A.m1() takes 2 positional arguments but 5 were given', 1] * 3)


def the_class_again():
    """A class statement that runs again makes another function."""
    def make(n):
        class A:
            def m(self, a): return n, a
        return A
    r = []
    for n in range(3):
        A = make(n)
        r += [on_class(A, A()), on_class(A, A())]
    return r


check('the_class_again', the_class_again, [(n, 1) for n in (0, 0, 1, 1, 2, 2)])


def built_in_types():
    def app(K, o): return K.append(o, 1)
    def keys(o): return o.fromkeys((1,))

    class L(list):
        def append(self, a): list.append(self, ('L', a))

    class D(dict):
        pass
    l, p = L(), []
    for _ in range(3):
        app(list, p), app(L, l), app(list, l)
    return p, l, [type(keys(d)).__name__ for d in ({}, D(), {}, D())]


check('built_in_types', built_in_types,
      ([1, 1, 1], [('L', 1), 1] * 3, ['dict', 'D', 'dict', 'D']))


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK ' + name if got is True else 'FAIL %s %s' % (name, got))
