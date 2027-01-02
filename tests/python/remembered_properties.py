"""The getter and setter of a property are remembered for a class, so each check
here reads and stores through a property first and then changes what the name means:
on the class, on a base, on a nearer class, on the instance or in the property.
"""

import contextlib
import functools


def outcome(f, *args):
    try:
        return f(*args)
    except Exception as e:
        return type(e).__name__, str(e)


def made():
    class A:
        def __init__(self):
            self._x = 1

        @property
        def x(self):
            return self._x

        @x.setter
        def x(self, v):
            self._x = v * 10

        @property
        def ro(self):
            return 'ro'

    class B(A):
        pass

    return A, B


def read(o):
    return outcome(lambda: o.x)


def store(o, v):
    def f():
        o.x = v
    return outcome(f)


def warm(*objects):
    for _ in range(3):
        for o in objects:
            o.x = 2
            o.x


def state(o, v=3):
    """What a read, a store and the next read come to, and where the value went."""
    return read(o), store(o, v), read(o), sorted(vars(o).items(), key=lambda kv: kv[0])


def unchanged():
    A, B = made()
    a, b = A(), B()
    warm(a, b)
    return state(a), state(b), [outcome(setattr, b, 'ro', 1) for _ in range(3)], b.ro


def each_change(change):
    """state() of an instance of each class, after change(A, B) on warm classes."""
    A, B = made()
    a, b = A(), B()
    warm(a, b)
    change(A, B)
    return state(a), state(b), state(B())


def class_value():
    return [each_change(f) for f in (
        lambda A, B: setattr(A, 'x', 5), lambda A, B: setattr(B, 'x', 5),
        lambda A, B: type.__setattr__(B, 'x', 5), lambda A, B: delattr(A, 'x'))]


def another_property():
    def getter(self):
        return 'new', self._x

    def setter(self, v):
        self._x = -v

    return [each_change(f) for f in (
        lambda A, B: setattr(A, 'x', property(getter)),
        lambda A, B: setattr(B, 'x', property(getter, setter)),
        lambda A, B: setattr(B, 'x', A.x.setter(setter)),
        lambda A, B: setattr(A, 'x', A.x.getter(getter)),
        lambda A, B: setattr(B, 'x', A.x.deleter(getter)),
        lambda A, B: setattr(B, 'x', A.x))]


def descriptors():
    class Data:
        def __get__(self, o, cls):
            return 'get'

        def __set__(self, o, v):
            o.__dict__['set'] = v

    class NonData:
        def __get__(self, o, cls):
            return 'get'

    return [each_change(f) for f in (
        lambda A, B: setattr(B, 'x', Data()), lambda A, B: setattr(A, 'x', NonData()),
        lambda A, B: setattr(B, 'x', functools.cached_property(lambda self: 'cached')))]


@contextlib.contextmanager
def patched(cls, name, new):
    """As mock.patch.object(cls, name, new) changes the class and puts it back."""
    own = vars(cls).get(name)
    setattr(cls, name, new)
    yield new
    if own is None:
        delattr(cls, name)
    else:
        setattr(cls, name, own)


class Recorder:
    """As mock.PropertyMock."""
    def __init__(self):
        self.calls = []

    def __get__(self, o, cls):
        self.calls.append(())
        return 8

    def __set__(self, o, v):
        self.calls.append(v)


def put_back():
    A, B = made()
    a, b = A(), B()
    warm(a, b)
    out = []
    with patched(B, 'x', 7):
        out.append((a.x, b.x))
    out.append((a.x, b.x, state(b)))
    with patched(A, 'x', Recorder()) as m:
        out.append((a.x, b.x))
        b.x = 4
        out.append(m.calls == [(), (), 4])
    out.append((a.x, b.x, state(b)))
    return out


def bases():
    A, B = made()

    class Other:
        x = 'other'

        def __init__(self):
            self._x = 1

    class C(B):
        pass

    c = C()
    warm(c)
    C.__bases__ = (Other, )
    first = state(c)
    c = C()
    C.__bases__ = (B, )
    return first, state(c)


def second_base():
    A, B = made()

    class M:
        pass

    class D(M, A):
        pass

    class E(A, M):
        pass

    d, e = D(), E()
    warm(d, e)
    M.x = 'm'
    first = state(d), state(e)
    del M.x
    return first, state(d), state(e)


def class_of_the_instance():
    A, B = made()

    class Other:
        x = 'other'

    a = A()
    warm(a)
    a.__class__ = Other
    first = state(a)
    del a.x
    a.__class__ = B
    return first, state(a)


def in_the_instance_dict():
    A, B = made()
    b = B()
    warm(b)
    b.__dict__['x'] = 'hidden'
    first = state(b)
    del B.__mro__[1].x
    return first, state(b)


def nearer_def():
    A, B = made()

    class C(B):
        def x(self):
            return 'method'

    class D(B):
        x = 'value'

    class E(B):
        __slots__ = 'x',

    class F(B):
        @B.x.getter
        def x(self):
            return 'F'

    class G(B):
        @B.x.setter
        def x(self, v):
            self._x = 'G', v

    b, objects = B(), [C(), D(), E(), F(), G()]
    warm(b)
    for o in objects[1:]:
        outcome(warm, o)
    c, d, e, f, g = objects
    return c.x(), state(c)[1:], state(d), state(e), state(f), state(g), state(b)


def read_only_again():
    """A nearer property without a setter, after and before a store through the base's."""
    A, B = made()

    class C(B):
        @property
        def x(self):
            return 'C', self._x

    class D(C):
        pass

    warm(A(), B())
    return [[state(o) for _ in range(3)] for o in (C(), D(), A())]


def with_hooks():
    A, B = made()
    log = []

    class C(B):
        def __getattr__(self, name):
            log.append(name)
            return 'missing'

        @property
        def bad(self):
            raise AttributeError('inside')

        @property
        def worse(self):
            raise ValueError('inside')

    c = C()
    warm(c)
    first = [(c.bad, outcome(lambda: c.worse)) for _ in range(3)], list(log)
    C.__setattr__ = lambda self, n, v: log.append((n, v))
    c.x = 6
    second = c.x, log[-1]
    del C.__setattr__
    C.__getattribute__ = lambda self, n: 'all'
    third = c.x
    del C.__getattribute__
    return first, second, third, state(c)


def raising_setter():
    class A:
        @property
        def x(self):
            return 1

        @x.setter
        def x(self, v):
            if v > 2:
                raise ValueError(v)
            self.seen = v

    a = A()
    return [store(a, v) for v in (1, 2, 3, 4, 1)], a.seen


def setter_shapes():
    class A:
        @property
        def x(self):
            return self._x

        @x.setter
        def x(self, v, w=5):
            self._x = v, w

        @property
        def y(self, z=3):
            return z

        @y.setter
        def y(self, *v):
            self._y = v

        x2 = x

        def put(self, v):
            self._z = v

        z = property(lambda self: self._z, put)

        @property
        def __private(self):
            return self._p

        @__private.setter
        def __private(self, v):
            self._p = v

        def go(self, v):
            self.__private = v
            return self.__private

    a = A()
    out = []
    for i in range(3):
        a.x = i
        a.y = i
        a.z = i
        out.append((a.x, a.y, a._y, a.z, a.x2, a.go(i)))
    a.x2 = 'two'
    return out, a.x


def setter_returns_and_calls():
    class A:
        calls = 0

        @property
        def x(self):
            return self._f

        @x.setter
        def x(self, f):
            A.calls += 1
            self._f = f
            return 'ignored'

        def through(self, v):
            return self.x(v)

    a = A()
    out = []
    for i in range(3):
        a.x = lambda v, i=i: (v, i)
        out.append((a.x('a'), a.through('b'), setattr(a, 'x', a.x), a.__setattr__('x', a.x),
                    object.__setattr__(a, 'x', a.x)))
    return out, A.calls


def nones():
    class A:
        @property
        def x(self):
            self.n = getattr(self, 'n', 0) + 1

    a = A()
    return [a.x for _ in range(3)], a.n


def recursive():
    class Node:
        def __init__(self, n):
            self.n = n

        @property
        def depth(self):
            return 0 if self.n == 0 else 1 + Node(self.n - 1).depth

        @property
        def forever(self):
            return self.forever

        @forever.setter
        def forever(self, v):
            self.forever = v

    n = Node(50)
    out = [n.depth, n.depth]
    for f in lambda: n.forever, lambda: setattr(n, 'forever', 1):
        try:
            f()
        except RecursionError:
            out.append('RecursionError')
    return out, n.depth


def builtin_subclasses():
    out = []
    for base, args in (int, (4,)), (str, ('s',)), (list, ([1],)), (dict, ()), (tuple, ((1,),)), (Exception, ('e',)):
        class S(base):
            @property
            def x(self):
                return self._x

            @x.setter
            def x(self, v):
                self._x = v, base.__name__

        s = S(*args)
        for i in range(3):
            s.x = i
        out.append(s.x)
        S.x = 'value'
        out.append(s.x)
    return out


RESULTS = {
    'unchanged': ((20, None, 30, [('_x', 30)]), (20, None, 30, [('_x', 30)]),
                 [('AttributeError', "property 'ro' of 'made.<locals>.B' object has no setter"),
                  ('AttributeError', "property 'ro' of 'made.<locals>.B' object has no setter"),
                  ('AttributeError', "property 'ro' of 'made.<locals>.B' object has no setter")],
                 'ro'),
    'class_value': [((5, None, 3, [('_x', 20), ('x', 3)]), (5, None, 3, [('_x', 20), ('x', 3)]),
                    (5, None, 3, [('_x', 1), ('x', 3)])),
                   ((20, None, 30, [('_x', 30)]), (5, None, 3, [('_x', 20), ('x', 3)]),
                    (5, None, 3, [('_x', 1), ('x', 3)])),
                   ((20, None, 30, [('_x', 30)]), (5, None, 3, [('_x', 20), ('x', 3)]),
                    (5, None, 3, [('_x', 1), ('x', 3)])),
                   ((('AttributeError', "'A' object has no attribute 'x'"), None, 3,
                     [('_x', 20), ('x', 3)]),
                    (('AttributeError', "'B' object has no attribute 'x'"), None, 3,
                     [('_x', 20), ('x', 3)]),
                    (('AttributeError', "'B' object has no attribute 'x'"), None, 3,
                     [('_x', 1), ('x', 3)]))],
    'another_property': [((('new', 20),
                          ('AttributeError', "property 'getter' of 'made.<locals>.A' object has no setter"),
                          ('new', 20), [('_x', 20)]),
                         (('new', 20),
                          ('AttributeError', "property 'getter' of 'made.<locals>.B' object has no setter"),
                          ('new', 20), [('_x', 20)]),
                         (('new', 1),
                          ('AttributeError', "property 'getter' of 'made.<locals>.B' object has no setter"),
                          ('new', 1), [('_x', 1)])),
                        ((20, None, 30, [('_x', 30)]), (('new', 20), None, ('new', -3), [('_x', -3)]),
                         (('new', 1), None, ('new', -3), [('_x', -3)])),
                        ((20, None, 30, [('_x', 30)]), (20, None, -3, [('_x', -3)]),
                         (1, None, -3, [('_x', -3)])),
                        ((('new', 20), None, ('new', 30), [('_x', 30)]),
                         (('new', 20), None, ('new', 30), [('_x', 30)]),
                         (('new', 1), None, ('new', 30), [('_x', 30)])),
                        ((20, None, 30, [('_x', 30)]), (20, None, 30, [('_x', 30)]),
                         (1, None, 30, [('_x', 30)])),
                        ((20, None, 30, [('_x', 30)]), (20, None, 30, [('_x', 30)]),
                         (1, None, 30, [('_x', 30)]))],
    'descriptors': [((20, None, 30, [('_x', 30)]), ('get', None, 'get', [('_x', 20), ('set', 3)]),
                    ('get', None, 'get', [('_x', 1), ('set', 3)])),
                   (('get', None, 3, [('_x', 20), ('x', 3)]), ('get', None, 3, [('_x', 20), ('x', 3)]),
                    ('get', None, 3, [('_x', 1), ('x', 3)])),
                   ((20, None, 30, [('_x', 30)]),
                    (('TypeError',
                      'Cannot use cached_property instance without calling __set_name__ on it.'),
                     None, 3, [('_x', 20), ('x', 3)]),
                    (('TypeError',
                      'Cannot use cached_property instance without calling __set_name__ on it.'),
                     None, 3, [('_x', 1), ('x', 3)]))],
    'put_back': [(20, 7), (20, 20, (20, None, 30, [('_x', 30)])), (8, 8), True,
                (20, 30, (30, None, 30, [('_x', 30)]))],
    'bases': (('other', None, 3, [('_x', 20), ('x', 3)]), (1, None, 30, [('_x', 30)])),
    'second_base': ((('m', None, 3, [('_x', 20), ('x', 3)]), (20, None, 30, [('_x', 30)])),
                   (20, None, 30, [('_x', 30), ('x', 3)]), (30, None, 30, [('_x', 30)])),
    'class_of_the_instance': (('other', None, 3, [('_x', 20), ('x', 3)]), (20, None, 30, [('_x', 30)])),
    'in_the_instance_dict': ((20, None, 30, [('_x', 30), ('x', 'hidden')]),
                            ('hidden', None, 3, [('_x', 30), ('x', 3)])),
    'nearer_def': ('method', (None, 3, [('_x', 1), ('x', 3)]), (2, None, 3, [('_x', 1), ('x', 3)]),
                  (2, None, 3, [('_x', 1)]), ('F', None, 'F', [('_x', 30)]),
                  (('G', 2), None, ('G', 3), [('_x', ('G', 3))]), (20, None, 30, [('_x', 30)])),
    'read_only_again': [[(('C', 1),
                         ('AttributeError',
                          "property 'x' of 'read_only_again.<locals>.C' object has no setter"),
                         ('C', 1), [('_x', 1)]),
                        (('C', 1),
                         ('AttributeError',
                          "property 'x' of 'read_only_again.<locals>.C' object has no setter"),
                         ('C', 1), [('_x', 1)]),
                        (('C', 1),
                         ('AttributeError',
                          "property 'x' of 'read_only_again.<locals>.C' object has no setter"),
                         ('C', 1), [('_x', 1)])],
                       [(('C', 1),
                         ('AttributeError',
                          "property 'x' of 'read_only_again.<locals>.D' object has no setter"),
                         ('C', 1), [('_x', 1)]),
                        (('C', 1),
                         ('AttributeError',
                          "property 'x' of 'read_only_again.<locals>.D' object has no setter"),
                         ('C', 1), [('_x', 1)]),
                        (('C', 1),
                         ('AttributeError',
                          "property 'x' of 'read_only_again.<locals>.D' object has no setter"),
                         ('C', 1), [('_x', 1)])],
                       [(1, None, 30, [('_x', 30)]), (30, None, 30, [('_x', 30)]),
                        (30, None, 30, [('_x', 30)])]],
    'with_hooks': (([('missing', ('ValueError', 'inside')), ('missing', ('ValueError', 'inside')),
                    ('missing', ('ValueError', 'inside'))],
                   ['bad', 'bad', 'bad']),
                  (20, ('x', 6)), 'all', (20, None, 30, [('_x', 30)])),
    'raising_setter': ([None, None, ('ValueError', '3'), ('ValueError', '4'), None], 1),
    'setter_shapes': ([((0, 5), 3, (0,), 0, (0, 5), 0), ((1, 5), 3, (1,), 1, (1, 5), 1),
                      ((2, 5), 3, (2,), 2, (2, 5), 2)],
                     ('two', 5)),
    'setter_returns_and_calls': ([(('a', 0), ('b', 0), None, None, None), (('a', 1), ('b', 1), None, None, None),
                                 (('a', 2), ('b', 2), None, None, None)],
                                12),
    'nones': ([None, None, None], 3),
    'recursive': ([50, 50, 'RecursionError', 'RecursionError'], 50),
    'builtin_subclasses': [(2, 'int'), 'value', (2, 'str'), 'value', (2, 'list'), 'value', (2, 'dict'), 'value',
                          (2, 'tuple'), 'value', (2, 'Exception'), 'value'],
}


def actual():
    return {f.__name__: f() for f in (
        unchanged, class_value, another_property, descriptors, put_back, bases, second_base,
        class_of_the_instance, in_the_instance_dict, nearer_def, read_only_again, with_hooks, raising_setter,
        setter_shapes, setter_returns_and_calls, nones, recursive, builtin_subclasses)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))
