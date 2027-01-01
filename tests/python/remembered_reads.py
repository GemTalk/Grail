"""A read of an attribute answers what the class and the object hold now.

Grail remembers, per class, where a full read of a name ended: a method, a class
attribute, or nothing.  Each check here reads a name, changes something, and
reads it again.  ``RESULTS'' is CPython 3.14's.
"""


def methods():
    class A:
        def m(self, a=1):
            return ('A.m', a)

    class B(A):
        pass
    o, p = B(), B()
    f, g = o.m, o.m
    out = [f(2), f is g, f == g, f == p.m, f.__self__ is o, f.__name__, hash(f) == hash(g)]
    f = o.m
    o.m = lambda a=1: ('own', a)
    out += [o.m(), p.m(), f()]
    del o.m
    out.append(o.m())
    B.m = lambda self, a=1: ('B.m', a)
    out += [o.m(), f()]
    del B.m
    out.append(o.m(3))
    B.m = 7
    out += [o.m, f()]
    return out


def methods_by_bases():
    class A:
        def m(self):
            return 'A'

    class B:
        def m(self):
            return 'B'

    class C(A):
        pass
    o = C()
    out = [(o.m)(), [o.m][0]()]
    C.__bases__ = (B,)
    out.append([o.m][0]())

    class D(A):
        def m(self):
            return 'D'
    o.__class__ = D
    out.append([o.m][0]())
    return out


def class_side_methods():
    class A:
        @classmethod
        def c(cls):
            return cls.__name__

        @staticmethod
        def s():
            return 's'

    class B(A):
        pass
    o = B()
    fs = [o.c, o.s, o.c, o.s]
    out = [f() for f in fs]
    A.c = lambda self: 'function'
    A.s = 5
    return out + [[o.c][0](), o.s]


def class_attributes():
    class A:
        x = 1
        y = [1]

    class B(A):
        pass
    a, b = A(), B()
    out = [a.x, b.x, A.x, B.x, a.x, b.x, A.x, B.x, a.y is b.y]
    A.x = 2
    out += [a.x, b.x, A.x, B.x]
    B.x = 3
    out += [a.x, b.x, A.x, B.x]
    b.x = 4
    out += [b.x, B.x, B().x]
    del b.x
    out.append(b.x)
    del B.x
    out += [b.x, B.x]
    A.x += 10
    A.x += 10
    out += [a.x, b.x, A.x, B.x]
    return out


def class_attribute_deleted():
    class A:
        x = 1
    o = A()
    out = [o.x, o.x, A.x, A.x]
    del A.x
    for f in (lambda: o.x, lambda: A.x) * 2:
        try:
            out.append(f())
        except AttributeError as e:
            out.append(str(e))
    A.x = 5
    return out + [o.x, A.x]


def class_attribute_that_binds():
    def f(self=None):
        return 'bound' if self is not None else 'plain'

    class D:
        def __get__(self, obj, cls):
            return ('get', obj is not None, cls.__name__)

    class A:
        x = f
        d = D()
        n = len
    o = A()
    out = [[o.x][0](), [o.x][0](), [A.x][0](), [A.x][0](), o.d, o.d, A.d, A.d, o.n('ab'), o.n('ab')]

    class P:
        z = 1
    o = P()
    out += [o.z, o.z, P.z]
    P.z = property(lambda self: 'property')
    out += [o.z, type(P.z).__name__]
    return out


def becomes_a_descriptor():
    class V:
        pass

    class A:
        v = V()
    o = A()
    out = [type(o.v).__name__, type(o.v).__name__, type(A.v).__name__]
    V.__get__ = lambda self, obj, cls: 'got'
    return out + [o.v, A.v]


def class_attribute_by_bases():
    class A:
        x = 'A'

    class B:
        x = 'B'

    class C(A):
        pass
    o = C()
    out = [o.x, C.x, o.x, C.x]
    C.__bases__ = (B,)
    out += [o.x, C.x]

    class D(A):
        def x(self):
            return 'def'
    return out + [D().x(), D().x()]


def absent():
    class A:
        pass

    class B(A):
        pass
    o = B()

    def look():
        try:
            return o.zz
        except AttributeError as e:
            return (str(e), e.name, e.obj is o)
    out = [getattr(o, 'zz', 0), hasattr(o, 'zz'), getattr(o, 'zz', 0), hasattr(o, 'zz'), look(), look()]
    o.zz = 1
    out += [getattr(o, 'zz', 0), hasattr(o, 'zz'), hasattr(B(), 'zz')]
    del o.zz
    out.append(hasattr(o, 'zz'))
    A.zz = 2
    out += [getattr(o, 'zz', 0), hasattr(o, 'zz')]
    del A.zz
    out += [getattr(o, 'zz', 0), hasattr(o, 'zz')]
    A.zz = property(lambda self: 3)
    out += [getattr(o, 'zz', 0), hasattr(o, 'zz')]
    return out


def absent_then_hooked():
    class A:
        pass
    o = A()
    out = [hasattr(o, 'zz'), hasattr(o, 'zz')]
    A.__getattr__ = lambda self, name: 'hook ' + name
    out.append(getattr(o, 'zz', 0))
    del A.__getattr__
    out.append(getattr(o, 'zz', 0))
    A.__getattribute__ = lambda self, name: 'all ' + name
    out.append(getattr(o, 'zz', 0))
    return out


def absent_by_bases():
    class A:
        pass

    class B:
        zz = 'B'

    class C(A):
        pass
    o = C()
    out = [hasattr(o, 'zz'), hasattr(o, 'zz')]
    C.__bases__ = (B,)
    out.append(getattr(o, 'zz', 0))
    C.__bases__ = (A,)
    out.append(getattr(o, 'zz', 0))
    o.__class__ = B
    out.append(getattr(o, 'zz', 0))
    return out


def absent_called():
    class A:
        pass
    o = A()
    out = []
    for i in range(3):
        try:
            o.zz(1)
        except AttributeError as e:
            out.append(str(e))
    A.zz = lambda self, a: ('called', a)
    return out + [o.zz(1), o.zz(2)]


def class_attribute_called():
    class K:
        def __init__(self, a):
            self.a = a

    class A:
        k = K
        n = 3
    o = A()
    out = [o.k, o.k][0] is K
    out = [out, o.k(1).a, o.k(2).a, A.k(3).a, A.k(4).a]
    for i in range(2):
        o.n, A.n
        for f in (lambda: o.n(1), lambda: A.n(1), lambda: o.n(), lambda: A.n(1, 2)):
            try:
                out.append(f())
            except TypeError as e:
                out.append(str(e))
    return out


def slots():
    class A:
        x = 'A'

    class S(A):
        __slots__ = ('x', 'y')

        def m(self):
            return 'm'
    o = S()
    out = [hasattr(o, 'x'), hasattr(o, 'y'), hasattr(o, 'x'), [o.m][0]()]
    o.x = 1
    out += [o.x, type(S.x).__name__]
    del o.x
    return out + [hasattr(o, 'x'), A().x]


def metaclasses():
    class M(type):
        y = 'meta'

        @property
        def p(cls):
            return 'meta p'

    class A(metaclass=M):
        x = 1
        p = 'own'
    out = [A.x, A.x, A.y, A.y, A.p, A.p, A().x, A().p, hasattr(A(), 'y'), hasattr(A(), 'y')]
    M.x = property(lambda cls: 'meta x')
    out += [A.x, A().x]
    A.y = 'own'
    return out + [A.y, A().y]


def special_names():
    class A:
        def __enter__(self):
            return 'in'

        def __len__(self):
            return 3
    o = A()
    out = [[o.__enter__][0](), [o.__enter__][0](), [o.__len__][0](), hasattr(o, '__exit__'), hasattr(o, '__exit__')]
    A.__exit__ = lambda self, *a: None
    A.__len__ = lambda self: 4
    return out + [hasattr(o, '__exit__'), [o.__len__][0](), len(o)]


def built_ins():
    l = []
    f = l.append
    f(1)
    l.append(2)
    g = l.append
    g(3)

    class L(list):
        z = 1

        def append(self, x):
            super().append(-x)
    m = L()
    [m.append][0](4)
    [m.append][0](5)
    out = [l, f == g, f == [].append, list(m), m.z, m.z, L.z, hasattr(m, 'q'), hasattr(m, 'q')]
    L.q = 1
    L.z = 2
    del L.append
    [m.append][0](6)
    return out + [hasattr(m, 'q'), m.z, L.z, list(m)]


def many_names():
    class A:
        pass
    o = A()
    out = [any(hasattr(o, 'n%d' % i) for i in range(700))]
    A.n3 = A.n690 = 1
    return out + [[i for i in range(700) if hasattr(o, 'n%d' % i)]]


RESULTS = {
    'methods': [('A.m', 2), False, True, False, True, 'm', True, ('own', 1), ('A.m', 1), ('A.m', 1),
               ('A.m', 1), ('B.m', 1), ('A.m', 1), ('A.m', 3), 7, ('A.m', 1)],
    'methods_by_bases': ['A', 'A', 'B', 'D'],
    'class_side_methods': ['B', 's', 'B', 's', 'function', 5],
    'class_attributes': [1, 1, 1, 1, 1, 1, 1, 1, True, 2, 2, 2, 2, 2, 3, 2, 3, 4, 3, 3, 3, 2, 2, 22, 22, 22, 22],
    'class_attribute_deleted': [1, 1, 1, 1, "'A' object has no attribute 'x'", "type object 'A' has no attribute 'x'",
                               "'A' object has no attribute 'x'", "type object 'A' has no attribute 'x'", 5, 5],
    'class_attribute_that_binds': ['bound', 'bound', 'plain', 'plain', ('get', True, 'A'), ('get', True, 'A'),
                                  ('get', False, 'A'), ('get', False, 'A'), 2, 2, 1, 1, 1, 'property', 'property'],
    'becomes_a_descriptor': ['V', 'V', 'V', 'got', 'got'],
    'class_attribute_by_bases': ['A', 'A', 'A', 'A', 'B', 'B', 'def', 'def'],
    'absent': [0, False, 0, False, ("'B' object has no attribute 'zz'", 'zz', True),
              ("'B' object has no attribute 'zz'", 'zz', True), 1, True, False, False, 2, True, 0,
              False, 3, True],
    'absent_then_hooked': [False, False, 'hook zz', 0, 'all zz'],
    'absent_by_bases': [False, False, 'B', 0, 'B'],
    'absent_called': ["'A' object has no attribute 'zz'", "'A' object has no attribute 'zz'",
                     "'A' object has no attribute 'zz'", ('called', 1), ('called', 2)],
    'class_attribute_called': [True, 1, 2, 3, 4, "'int' object is not callable", "'int' object is not callable",
                              "'int' object is not callable", "'int' object is not callable",
                              "'int' object is not callable", "'int' object is not callable",
                              "'int' object is not callable", "'int' object is not callable"],
    'slots': [False, False, False, 'm', 1, 'member_descriptor', False, 'A'],
    'metaclasses': [1, 1, 'meta', 'meta', 'meta p', 'meta p', 1, 'own', False, False, 'meta x', 1, 'own',
                   'own'],
    'special_names': ['in', 'in', 3, False, False, True, 4, 4],
    'built_ins': [[1, 2, 3], True, False, [-4, -5], 1, 1, 1, False, False, True, 2, 2, [-4, -5, 6]],
    'many_names': [False, [3, 690]],
}


def actual():
    return {f.__name__: f() for f in (
        methods, methods_by_bases, class_side_methods, class_attributes,
        class_attribute_deleted, class_attribute_that_binds, becomes_a_descriptor,
        class_attribute_by_bases, absent, absent_then_hooked, absent_by_bases,
        absent_called, class_attribute_called, slots, metaclasses, special_names,
        built_ins, many_names)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))
