"""What Grail remembers about a class -- where ``o.x = v'' puts its value, what
isinstance() answers, which names an instance has not -- goes on being what
Python says after the class changes (#1440, #2809).

Each check asks three times, changes something, and asks again.
"""

import abc
import dataclasses
import enum
import types


def outcome(f, *args):
    try:
        return f(*args)
    except Exception as e:
        return type(e).__name__, str(e)


def put(o, value):
    """``o.x = value'', and what o has then."""
    try:
        o.x = value
    except Exception as e:
        return type(e).__name__, str(e)
    return o.x, o.__dict__.get('x', 'not its own') if hasattr(o, '__dict__') else 'no dict'


def made():
    class A:
        pass

    class B(A):
        def __init__(self):
            self.y = 1
    return A, B


class Data:
    """A data descriptor that keeps what it is given to itself."""
    log = ()

    def __get__(self, o, owner):
        return self if o is None else ('got', self.log)

    def __set__(self, o, value):
        self.log += (value,)


def stores_meet_a_property():
    out = []
    for where in range(2):
        classes = made()
        b = classes[1]()
        out += [put(b, i) for i in range(3)]
        seen = []
        classes[where].x = property(lambda self: ('p', len(seen)), lambda self, v: seen.append(v))
        out += [put(b, 'after'), put(b, 'again'), list(seen), b.__dict__['x']]
        classes[where].x = property(lambda self: 'read only')
        out.append(put(b, 'refused')[0])
        del classes[where].x
        out += [b.x, put(b, 'last')]
    return out


def stores_meet_a_descriptor():
    A, B = made()
    b = B()
    out = [put(b, i) for i in range(3)]
    A.x = Data()
    out += [put(b, 4), put(b, 5), b.__dict__['x']]
    A.x = 'plain'
    out += [put(b, 6), A.x]
    del A.x

    class Later:
        def __get__(self, o, owner):
            return 'non-data'
    A.x = Later()
    out += [put(b, 7), put(B(), 8), B().x]
    Later.__set__ = lambda self, o, v: out.append(('set', v))
    out += [put(b, 9), b.__dict__['x']]
    del Later.__set__
    return out + [put(b, 10)]


def stores_meet_setattr():
    A, B = made()
    b = B()
    out = [put(b, i) for i in range(3)]

    def hook(self, name, value):
        out.append((name, value))
        object.__setattr__(self, name, ('hooked', value))
    A.__setattr__ = hook
    out += [put(b, 3), put(A(), 4)]
    del A.__setattr__
    out.append(put(b, 5))

    class C(A):
        def __setattr__(self, name, value):
            super().__setattr__(name, value * 2)
    c = C()
    return out + [put(c, i) for i in range(1, 4)]


def setattr_on_a_base():
    """A hook assigned to a base is asked by stores in a subclass's methods."""
    class A:
        pass

    class B(A):
        def __init__(self):
            self.y = 1

        def put(self):
            self.y = 2
            self.y += 1

    class C(B):
        def more(self):
            self.z = 3

    class Own(A):
        def __setattr__(self, name, value):
            log.append(('own', name))

        def put(self):
            self.y = 2
    log = []

    def run():
        log.clear()
        for cls, names in ((B, 'put'), (C, 'put more'), (Own, 'put')):
            o = cls()
            for name in names.split():
                getattr(o, name)()
            log.append((cls.__name__, sorted(o.__dict__.items())))
        return list(log)
    out = [run()]

    def hook(self, name, value):
        log.append((name, value))
        object.__setattr__(self, name, value * 10)
    A.__setattr__ = hook
    out.append(run())
    B.__setattr__ = lambda self, name, value: log.append(('B', name))
    try:
        out.append(run())
    except AttributeError as e:
        out.append(str(e))
    del B.__setattr__, A.__setattr__
    return out + [run() == out[0]]


def stores_meet_methods():
    """An instance's own attribute over a method of its class."""
    class A:
        def x(self):
            return 'A.x'

        def call(self):
            return self.x()
    out = []
    for value in (lambda: 'own', 5, str, 'text', None):
        a = A()
        out.append(a.call())
        for _ in range(3):
            a.x = value
        out += [outcome(a.call), outcome(lambda: a.x()), A().call()]
        del a.x
        out.append(a.call())

    class E:
        pass
    e = E()
    for i in range(3):
        e.x = lambda i=i: ('own', i)
    out.append(e.x())
    E.x = lambda self: 'later def'
    out += [e.x(), E().x()]
    e.x = 7
    out += [e.x, outcome(lambda: e.x()), E().x()]
    return out


def stores_in_slots():
    class S:
        __slots__ = ('x', 'y')

    class T(S):
        pass

    class U(S):
        __slots__ = ()
    out = []
    for cls in (S, T, U):
        o = cls()
        out += [put(o, i) for i in range(3)]
        del o.x
        out += [hasattr(o, 'x'), put(o, 'again')]
        out.append([outcome(setattr, o, 'z', i) is None for i in range(3)])
    S.x = property(lambda self: 'p')
    return out + [T().x, put(T(), 1)[0]]


def stores_change_class():
    class A:
        pass

    class B:
        x = Data()
    a = A()
    out = [put(a, i) for i in range(3)]
    a.__class__ = B
    out += [put(a, 3), a.__dict__['x']]
    a.__class__ = A
    out += [put(a, 4)]

    class C(A):
        pass
    c = C()
    out += [put(c, i) for i in range(3)]

    class D:
        x = Data()
    try:
        C.__bases__ = (D,)
    except TypeError:
        return out + ['refused']
    return out + [put(c, 5)]


def stores_by_other_ways():
    A, B = made()
    b = B()
    for i in range(3):
        setattr(b, 'x', i)
        object.__setattr__(b, 'w', i)
        b.__dict__['v'] = i
    out = [dict(b.__dict__)]
    b.__dict__ = {'x': 'swapped'}
    out += [b.x, put(b, 1), dict(b.__dict__), outcome(setattr, b, 5, 1)]
    A.x = Data()
    setattr(b, 'x', 'to data')
    object.__setattr__(b, 'x', 'to data too')
    out += [b.x, b.__dict__['x']]

    @dataclasses.dataclass(frozen=True)
    class F:
        x: int = 1
    f = F()
    out += [type(outcome(lambda: put(f, 2))).__name__, [put(f, i)[0] for i in range(3)], f.x]

    class E(Exception):
        pass
    e = E()
    out += [put(e, i) for i in range(3)]
    E.x = Data()
    return out + [put(e, 4)]


def is_plain():
    A, B = made()
    b = B()
    out = [(isinstance(b, A), isinstance(b, int), isinstance(b, (str, A)), isinstance(A(), B),
            isinstance(b, object), isinstance(b, type), isinstance(b, (int, (str, B))))
           for _ in range(3)]

    class N(int):
        pass
    out += [(isinstance(N(3), int), isinstance(N(3), float), isinstance(N(3), A),
             isinstance(3, N)) for _ in range(3)]
    return out


def is_after_new_bases():
    class X:
        pass

    class Y:
        pass

    class P(X):
        pass

    class Q(P):
        pass
    q = Q()
    out = [(isinstance(q, X), isinstance(q, Y)) for _ in range(3)]
    P.__bases__ = (Y,)
    out.append((isinstance(q, X), isinstance(q, Y)))
    P.__bases__ = (X, Y)
    out.append((isinstance(q, X), isinstance(q, Y)))
    q.__class__ = X
    return out + [(isinstance(q, Q), isinstance(q, X))]


def is_by_metaclass():
    class Meta(type):
        def __instancecheck__(cls, o):
            out.append('asked')
            return len(out) % 2 == 0

    class Later(type):
        pass
    out = []

    class C(metaclass=Meta):
        pass

    class D(metaclass=Later):
        pass

    class E:
        pass
    e = E()
    got = [isinstance(e, C) for _ in range(4)]
    got += [isinstance(e, D) for _ in range(3)]
    Later.__instancecheck__ = lambda cls, o: True
    got.append(isinstance(e, D))
    del Later.__instancecheck__
    got.append(isinstance(e, D))
    return got, out


def is_by_abc():
    class A(abc.ABC):
        pass

    class S(abc.ABC):
        @classmethod
        def __subclasshook__(cls, c):
            return hasattr(c, 'sized')

    class E:
        pass
    e = E()
    out = [(isinstance(e, A), isinstance(e, S)) for _ in range(3)]
    A.register(E)
    return out + [isinstance(e, A) for _ in range(3)]


def is_by_dunder_class():
    """Each instance may claim another class."""
    class A:
        pass

    class Claims:
        def __init__(self, c):
            self.c = c

        @property
        def __class__(self):
            return self.c

    class Proxy:
        def __init__(self, o):
            object.__setattr__(self, 'o', o)

        def __getattribute__(self, name):
            return getattr(object.__getattribute__(self, 'o'), name)
    return [(isinstance(Claims(c), A), isinstance(Claims(c), int), isinstance(Claims(c), Claims),
             isinstance(Proxy(c()), A), isinstance(Proxy(c()), int)) for c in (A, int, A, int)]


def is_library():
    class Color(enum.Enum):
        RED = 1

    class Num(enum.IntEnum):
        ONE = 1
    both = ExceptionGroup('g', [ValueError()])

    class G(ExceptionGroup):
        pass
    return [(isinstance(Color.RED, Color), isinstance(Color.RED, int), isinstance(Num.ONE, int),
             isinstance(Num.ONE, enum.Enum), isinstance(both, Exception),
             isinstance(G('g', [ValueError()]), Exception), isinstance(Color, type),
             isinstance(Color.RED, types.FunctionType)) for _ in range(3)]


def absent_names():
    A, B = made()
    b = B()

    def asks():
        return hasattr(b, 'x'), getattr(b, 'x', 'default'), outcome(getattr, b, 'x')
    out = [asks() for _ in range(3)]
    b.x = 1
    out.append(asks())
    del b.x
    out.append(asks())
    b.__dict__['x'] = 'in dict'
    out.append(asks())
    b.__dict__.clear()
    out.append(asks())
    A.x = 'on the class'
    out.append(asks())
    del A.x
    out += [asks(), asks()]
    A.__getattr__ = lambda self, name: 'hook ' + name
    out.append(asks())
    del A.__getattr__
    out.append(asks())
    A.__getattribute__ = lambda self, name: 'all ' + name
    out.append(asks())
    del A.__getattribute__
    out.append(asks())
    b.__class__ = type('Z', (), {'x': 'of Z'})
    return out + [asks()]


def absent_slots():
    class S:
        __slots__ = ('x',)
    s, t = S(), S()
    out = [(hasattr(s, 'x'), getattr(s, 'x', 'default')) for _ in range(3)]
    t.x = 1
    out.append((hasattr(s, 'x'), hasattr(t, 'x'), getattr(t, 'x', 'default')))
    s.x = None
    del t.x
    out.append((hasattr(s, 'x'), getattr(s, 'x', 'default'), hasattr(t, 'x')))

    class K:
        def fill(self):
            self.x = 1
    k = K()
    out += [hasattr(k, 'x') for _ in range(3)]
    k.fill()
    return out + [hasattr(k, 'x'), hasattr(K(), 'x')]


def no_repr():
    """``__repr__ = None'' refuses repr(), on a class over a built-in too."""
    class A:
        __repr__ = None

    class L(list):
        __repr__ = None

    class I(int):
        __repr__ = None

    class Meta(type):
        __repr__ = None

    class M(metaclass=Meta):
        pass

    class Later:
        pass
    later = Later()
    out = [outcome(repr, o) for o in (A(), L((1,)), I(3), M) for _ in range(2)]
    out.append(repr(later).startswith('<'))
    Later.__repr__ = None
    out.append(outcome(repr, later))
    Later.__repr__ = lambda self: 'fine'
    return out + [repr(later), repr([1, 'a', None, 2.5, (3,), {4: {5}}]), repr(len), repr(int),
                  repr(b'b'), repr(range(3)), repr(types.ModuleType('m'))]


RESULTS = {
    'stores_meet_a_property': [(0, 0), (1, 1), (2, 2), (('p', 1), 2), (('p', 2), 2), ['after', 'again'], 2,
                              'AttributeError', 2, ('last', 'last'), (0, 0), (1, 1), (2, 2), (('p', 1), 2),
                              (('p', 2), 2), ['after', 'again'], 2, 'AttributeError', 2, ('last', 'last')],
    'stores_meet_a_descriptor': [(0, 0), (1, 1), (2, 2), (('got', (4,)), 2), (('got', (4, 5)), 2), 2, (6, 6), 'plain',
                                (7, 7), (8, 8), 'non-data', ('set', 9), ('non-data', 7), 7, (10, 10)],
    'stores_meet_setattr': [(0, 0), (1, 1), (2, 2), ('x', 3), ('x', 4), (('hooked', 3), ('hooked', 3)),
                           (('hooked', 4), ('hooked', 4)), (5, 5), (2, 2), (4, 4), (6, 6)],
    'setattr_on_a_base': [[('B', [('y', 3)]), ('C', [('y', 3), ('z', 3)]), ('own', 'y'), ('Own', [])],
                         [('y', 1), ('y', 2), ('y', 21), ('B', [('y', 210)]), ('y', 1), ('y', 2), ('y', 21),
                          ('z', 3), ('C', [('y', 210), ('z', 30)]), ('own', 'y'), ('Own', [])],
                         "'B' object has no attribute 'y'", True],
    'stores_meet_methods': ['A.x', 'own', 'own', 'A.x', 'A.x', 'A.x',
                           ('TypeError', "'int' object is not callable"),
                           ('TypeError', "'int' object is not callable"), 'A.x', 'A.x', 'A.x', '', '', 'A.x',
                           'A.x', 'A.x', ('TypeError', "'str' object is not callable"),
                           ('TypeError', "'str' object is not callable"), 'A.x', 'A.x', 'A.x',
                           ('TypeError', "'NoneType' object is not callable"),
                           ('TypeError', "'NoneType' object is not callable"), 'A.x', 'A.x', ('own', 2),
                           ('own', 2), 'later def', 7, ('TypeError', "'int' object is not callable"),
                           'later def'],
    'stores_in_slots': [(0, 'no dict'), (1, 'no dict'), (2, 'no dict'), False, ('again', 'no dict'),
                       [False, False, False], (0, 'not its own'), (1, 'not its own'), (2, 'not its own'),
                       False, ('again', 'not its own'), [True, True, True], (0, 'no dict'), (1, 'no dict'),
                       (2, 'no dict'), False, ('again', 'no dict'), [False, False, False], 'p',
                       'AttributeError'],
    'stores_change_class': [(0, 0), (1, 1), (2, 2), (('got', (3,)), 2), 2, (4, 4), (0, 0), (1, 1), (2, 2),
                           (('got', (5,)), 2)],
    'stores_by_other_ways': [{'v': 2, 'w': 2, 'x': 2, 'y': 1}, 'swapped', (1, 1), {'x': 1},
                            ('TypeError', "attribute name must be string, not 'int'"),
                            ('got', ('to data', 'to data too')), 1, 'tuple',
                            ['FrozenInstanceError', 'FrozenInstanceError', 'FrozenInstanceError'], 1, (0, 0),
                            (1, 1), (2, 2), (('got', (4,)), 2)],
    'is_plain': [(True, False, True, False, True, False, True),
                (True, False, True, False, True, False, True),
                (True, False, True, False, True, False, True), (True, False, False, False),
                (True, False, False, False), (True, False, False, False)],
    'is_after_new_bases': [(True, False), (True, False), (True, False), (False, True), (True, True),
                          (False, True)],
    'is_by_metaclass': ([False, True, False, True, False, False, False, True, False],
                       ['asked', 'asked', 'asked', 'asked']),
    'is_by_abc': [(False, False), (False, False), (False, False), True, True, True],
    'is_by_dunder_class': [(True, False, True, True, False), (False, True, True, False, True),
                          (True, False, True, True, False), (False, True, True, False, True)],
    'is_library': [(True, False, True, True, True, True, True, False),
                  (True, False, True, True, True, True, True, False),
                  (True, False, True, True, True, True, True, False)],
    'absent_names': [(False, 'default', ('AttributeError', "'B' object has no attribute 'x'")),
                    (False, 'default', ('AttributeError', "'B' object has no attribute 'x'")),
                    (False, 'default', ('AttributeError', "'B' object has no attribute 'x'")),
                    (True, 1, 1),
                    (False, 'default', ('AttributeError', "'B' object has no attribute 'x'")),
                    (True, 'in dict', 'in dict'),
                    (False, 'default', ('AttributeError', "'B' object has no attribute 'x'")),
                    (True, 'on the class', 'on the class'),
                    (False, 'default', ('AttributeError', "'B' object has no attribute 'x'")),
                    (False, 'default', ('AttributeError', "'B' object has no attribute 'x'")),
                    (True, 'hook x', 'hook x'),
                    (False, 'default', ('AttributeError', "'B' object has no attribute 'x'")),
                    (True, 'all x', 'all x'),
                    (False, 'default', ('AttributeError', "'B' object has no attribute 'x'")),
                    (True, 'of Z', 'of Z')],
    'absent_slots': [(False, 'default'), (False, 'default'), (False, 'default'), (False, True, 1),
                    (True, None, False), False, False, False, True, False],
    'no_repr': [('TypeError', "'NoneType' object is not callable"),
               ('TypeError', "'NoneType' object is not callable"),
               ('TypeError', "'NoneType' object is not callable"),
               ('TypeError', "'NoneType' object is not callable"),
               ('TypeError', "'NoneType' object is not callable"),
               ('TypeError', "'NoneType' object is not callable"),
               ('TypeError', "'NoneType' object is not callable"),
               ('TypeError', "'NoneType' object is not callable"), True,
               ('TypeError', "'NoneType' object is not callable"), 'fine',
               "[1, 'a', None, 2.5, (3,), {4: {5}}]", '<built-in function len>', "<class 'int'>",
               "b'b'", 'range(0, 3)', "<module 'm'>"],
}


def actual():
    return {f.__name__: f() for f in (
        stores_meet_a_property, stores_meet_a_descriptor, stores_meet_setattr,
        setattr_on_a_base, stores_meet_methods, stores_in_slots, stores_change_class, stores_by_other_ways,
        is_plain, is_after_new_bases, is_by_metaclass, is_by_abc, is_by_dunder_class,
        is_library, absent_names, absent_slots, no_repr)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))
