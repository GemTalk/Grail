"""What Grail remembers about a class -- where ``o.x = v'' puts its value, what
isinstance() answers, which names an instance has not -- goes on being what
Python says after the class changes (#1440, #2809).

Each check asks three times, changes something, and asks again.
"""

import dataclasses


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


RESULTS = {
    'stores_meet_a_property': [(0, 0), (1, 1), (2, 2), (('p', 1), 2), (('p', 2), 2), ['after', 'again'], 2,
                              'AttributeError', 2, ('last', 'last'), (0, 0), (1, 1), (2, 2), (('p', 1), 2),
                              (('p', 2), 2), ['after', 'again'], 2, 'AttributeError', 2, ('last', 'last')],
    'stores_meet_a_descriptor': [(0, 0), (1, 1), (2, 2), (('got', (4,)), 2), (('got', (4, 5)), 2), 2, (6, 6), 'plain',
                                (7, 7), (8, 8), 'non-data', ('set', 9), ('non-data', 7), 7, (10, 10)],
    'stores_meet_setattr': [(0, 0), (1, 1), (2, 2), ('x', 3), ('x', 4), (('hooked', 3), ('hooked', 3)),
                           (('hooked', 4), ('hooked', 4)), (5, 5), (2, 2), (4, 4), (6, 6)],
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
}


def actual():
    return {f.__name__: f() for f in (
        stores_meet_a_property, stores_meet_a_descriptor, stores_meet_setattr,
        stores_meet_methods, stores_in_slots, stores_change_class, stores_by_other_ways)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))
