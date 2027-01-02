"""What a class reads from its metaclass: functions and descriptors stored there bind
to the class, a @classmethod or @staticmethod there is found, and a method is the
metaclass's function (#2475, #2605, #3115).

The classes of the first half are the module's own, which a store made at run time
reaches by another way than those made in a function.
"""

import functools


def outcome(f, *args):
    try:
        return f(*args)
    except Exception as e:
        return type(e).__name__, str(e)


def f(cls, *a):
    return 'f', cls.__name__, a


class Meta(type):
    """meta doc"""
    registry = {}

    def __new__(mcls, name, bases, ns):
        mcls.in_new = 'in_new'
        return super().__new__(mcls, name, bases, ns)

    def own(cls):
        return 'meta own'

    def plain(cls):
        return 'meta plain', cls.__name__


Meta.before = 'before'


class K(metaclass=Meta):
    def own(self):
        return 'K own'

    def stored_too(self):
        return 'K stored_too'


class L(K):
    pass


Meta.after = 'after'
Meta.m = f
Meta.stored_too = f
Meta.__doc__ = 'changed'
Meta.lam = lambda cls: cls.__name__


def stored_at_module_level():
    return [(k.in_new, k.before, k.after, k.registry is Meta.registry, k.__doc__, k.__name__,
             outcome(lambda: k.m()), outcome(lambda: k.m(1)), k.m.__self__ is k, k.m.__func__ is f,
             k.lam(), k.own(k()), k.stored_too(1), k.plain()) for k in (K, L)]


def the_instance_has_none():
    return [outcome(getattr, K(), n) for n in ('m', 'after', 'registry', 'plain')], Meta.m is f


def stored_and_deleted():
    Meta.passing = 1
    first = K.passing, L.passing
    Meta.passing = f
    second = K.passing(2), L.passing(2)
    del Meta.passing
    return first, second, outcome(lambda: K.passing)


def replaced():
    class M(type):
        reg = 1

        def d(cls):
            return 'def'

        def use(cls, n):
            return cls.d(), cls.late(n), cls.reg

    class C(metaclass=M):
        pass

    M.late = f
    out = [C.use(1)]
    M.reg = 2
    M.d = lambda cls: ('lambda', cls.__name__)
    out.append(C.use(2))
    M.late = staticmethod(f)
    out.append(outcome(C.use, M))
    M.late = classmethod(f)
    out.append(C.use(3))
    return out


class Get:
    def __get__(self, o, cls):
        return getattr(o, '__name__', o), cls.__name__


class DataGet(Get):
    def __set__(self, o, v):
        raise ValueError(v)


def descriptors():
    class M(type):
        g = Get()
        d = DataGet()
        over = Get()
        over_data = DataGet()
        pm = functools.partialmethod(f, 7)

        @functools.lru_cache
        def cached(cls, k):
            return cls.__name__, k

    class M2(M):
        pass

    class C(metaclass=M):
        def over(self):
            pass

        def over_data(self):
            pass

    class D(metaclass=M2):
        pass

    M.late = Get()
    M2.later = Get()
    return [(k.g, k.d, k.late, k.pm(8), k.cached(1)) for k in (C, D, C)], \
        (D.later, M.g, M2.late, type(C.over).__name__, C.over_data, outcome(setattr, C, 'd', 1))


def other_values():
    class Called:
        def __call__(self, *a):
            return 'called', a

    class M(type):
        pass

    class C(metaclass=M):
        pass

    M.called = Called()
    M.cls = int
    M.bound = [1, 1].count
    M.builtin = len
    M.none = None
    M.method = Meta.plain
    return C.called(1), C.cls('3'), C.bound(1), C.builtin('ab'), C.none, C.method()


def class_side():
    class M(type):
        @classmethod
        def cm(mcls):
            return mcls.__name__

        @classmethod
        def cma(mcls, a):
            return mcls.__name__, a

        @classmethod
        def cmk(mcls, a=1, *b, **k):
            return mcls.__name__, a, b, k

        @staticmethod
        def sm():
            return 's'

        @staticmethod
        def sma(a, b=2):
            return 's', a, b

        @classmethod
        def shared(mcls):
            return 'meta'

        def go(cls):
            return cls.cm(), cls.cma(1), cls.cmk(), cls.sm(), cls.sma(1)

        def __getattr__(cls, n):
            return 'missing ' + n

    class M2(M):
        pass

    class C(metaclass=M):
        @classmethod
        def shared(cls):
            return 'own'

    class D(metaclass=M2):
        pass

    return [(k.cm(), k.cma(1), k.cmk(2, 3, x=4), k.sm(), k.sma(5), k.go(), k.shared(), k.nowhere,
             type(k.cm).__name__, type(k.sm).__name__, k.cm.__self__.__name__, k.cm == type(k).cm,
             hasattr(k(), 'cm')) for k in (C, D, C)]


def the_function():
    out = []
    for k in K, L:
        b = k.plain
        out.append((b.__name__, b.__qualname__, b.__self__ is k, b.__func__ is Meta.plain,
                    b.__func__(L), b == k.plain, type(b).__name__, repr(b) ==
                    '<bound method Meta.plain of %r>' % k))
    return out


def stores_and_deletes():
    log = []

    class Both:
        def __get__(self, o, cls):
            return 'both'

        def __set__(self, o, v):
            log.append(('set', o.__name__, v))

        def __delete__(self, o):
            log.append(('delete', o.__name__))

    class M(type):
        d = Both()
        r = DataGet()
        n = Get()

        @property
        def p(cls):
            return 'p'

        @property
        def q(cls):
            return 'q'

        @q.setter
        def q(cls, v):
            log.append(('q', cls.__name__, v))

        @q.deleter
        def q(cls):
            log.append(('delete q', cls.__name__))

    class M2(M):
        pass

    class C(metaclass=M):
        pass

    class D(C, metaclass=M2):
        pass

    class Own(metaclass=M):
        d = r = n = p = q = 'own'

    M.late = Both()
    out = []
    for k in C, D, Own, C:
        for n in 'd', 'r', 'n', 'p', 'q', 'late':
            out.append((outcome(setattr, k, n, 1), outcome(getattr, k, n), vars(k).get(n),
                        outcome(delattr, k, n), outcome(getattr, k, n), n in vars(k)))
        k.d = 5
        k.late = 6
        del k.d, k.late
    return out, log


def the_nearer_def():
    class M(type):
        def a(cls, x):
            return 'meta', x

        def b(cls):
            return 'meta b'

        def c(cls):
            return 'meta c'

        def go(cls):
            return cls.a(1), outcome(lambda: cls.b()), cls.b(1), cls.c()

    class C(metaclass=M):
        def a(self):
            return 'own a', self

        @classmethod
        def b(cls, x):
            return 'own b', cls.__name__, x

    class D(C):
        pass

    return [(k.a(1), outcome(lambda: k.b()), k.b(1), k.c(), k.go()) for k in (C, D, C)]


def keywords():
    class M(type):
        def k(cls, a=1, *b, **k):
            return cls.__name__, a, b, k

        def go(cls):
            return cls.k(), cls.k(2), cls.k(2, 3, x=4), cls.k(*(5, 6), **{'y': 1})

    class C(metaclass=M):
        pass

    class D(C):
        pass

    first = C.go(), D.go()
    M.k = lambda cls, *a, **k: ('new', cls.__name__, a, k)
    second = C.go(), D.go()

    class Called:
        def __call__(self, *a, **k):
            return 'called', a, k

    M.k = Called()
    third = C.go()
    M.k = dict
    return first, second, third, outcome(C.go)


CHECKS = [stored_at_module_level, the_instance_has_none, stored_and_deleted, replaced,
          descriptors, other_values, class_side, the_function,
          stores_and_deletes, the_nearer_def, keywords]


def actual():
    return {check.__name__: outcome(check) for check in CHECKS}


RESULTS = {
    'stored_at_module_level': [('in_new', 'before', 'after', True, None, 'K', ('f', 'K', ()), ('f', 'K', (1,)), True,
                               True, 'K', 'K own', 'K stored_too', ('meta plain', 'K')),
                              ('in_new', 'before', 'after', True, None, 'L', ('f', 'L', ()), ('f', 'L', (1,)), True,
                               True, 'L', 'K own', 'K stored_too', ('meta plain', 'L'))],
    'the_instance_has_none': ([('AttributeError', "'K' object has no attribute 'm'"),
                              ('AttributeError', "'K' object has no attribute 'after'"),
                              ('AttributeError', "'K' object has no attribute 'registry'"),
                              ('AttributeError', "'K' object has no attribute 'plain'")],
                             True),
    'stored_and_deleted': ((1, 1), (('f', 'K', (2,)), ('f', 'L', (2,))),
                          ('AttributeError', "type object 'K' has no attribute 'passing'")),
    'replaced': [('def', ('f', 'C', (1,)), 1), (('lambda', 'C'), ('f', 'C', (2,)), 2),
                (('lambda', 'C'), ('f', 'M', ()), 2), (('lambda', 'C'), ('f', 'M', (3,)), 2)],
    'descriptors': ([(('C', 'M'), ('C', 'M'), ('C', 'M'), ('f', 'C', (7, 8)), ('C', 1)),
                    (('D', 'M2'), ('D', 'M2'), ('D', 'M2'), ('f', 'D', (7, 8)), ('D', 1)),
                    (('C', 'M'), ('C', 'M'), ('C', 'M'), ('f', 'C', (7, 8)), ('C', 1))],
                   (('D', 'M2'), (None, 'M'), (None, 'M2'), 'function', ('C', 'M'), ('ValueError', '1'))),
    'other_values': (('called', (1,)), 3, 2, 2, None, ('meta plain', 'C')),
    'class_side': [('M', ('M', 1), ('M', 2, (3,), {'x': 4}), 's', ('s', 5, 2),
                   ('M', ('M', 1), ('M', 1, (), {}), 's', ('s', 1, 2)), 'own', 'missing nowhere',
                   'method', 'function', 'M', True, False),
                  ('M2', ('M2', 1), ('M2', 2, (3,), {'x': 4}), 's', ('s', 5, 2),
                   ('M2', ('M2', 1), ('M2', 1, (), {}), 's', ('s', 1, 2)), 'meta', 'missing nowhere',
                   'method', 'function', 'M2', True, False),
                  ('M', ('M', 1), ('M', 2, (3,), {'x': 4}), 's', ('s', 5, 2),
                   ('M', ('M', 1), ('M', 1, (), {}), 's', ('s', 1, 2)), 'own', 'missing nowhere',
                   'method', 'function', 'M', True, False)],
    'the_function': [('plain', 'Meta.plain', True, True, ('meta plain', 'L'), True, 'method', True),
                    ('plain', 'Meta.plain', True, True, ('meta plain', 'L'), True, 'method', True)],
    'stores_and_deletes': ([(None, 'both', None, None, 'both', False),
                           (('ValueError', '1'), ('C', 'M'), None, ('AttributeError', '__delete__'), ('C', 'M'),
                            False),
                           (None, 1, 1, None, ('C', 'M'), False),
                           (('AttributeError',
                             "property 'p' of 'stores_and_deletes.<locals>.M' object has no setter"),
                            'p', None,
                            ('AttributeError',
                             "property 'p' of 'stores_and_deletes.<locals>.M' object has no deleter"),
                            'p', False),
                           (None, 'q', None, None, 'q', False), (None, 'both', None, None, 'both', False),
                           (None, 'both', None, None, 'both', False),
                           (('ValueError', '1'), ('D', 'M2'), None, ('AttributeError', '__delete__'),
                            ('D', 'M2'), False),
                           (None, 1, 1, None, ('D', 'M2'), False),
                           (('AttributeError',
                             "property 'p' of 'stores_and_deletes.<locals>.M2' object has no setter"),
                            'p', None,
                            ('AttributeError',
                             "property 'p' of 'stores_and_deletes.<locals>.M2' object has no deleter"),
                            'p', False),
                           (None, 'q', None, None, 'q', False), (None, 'both', None, None, 'both', False),
                           (None, 'both', 'own', None, 'both', True),
                           (('ValueError', '1'), ('Own', 'M'), 'own', ('AttributeError', '__delete__'),
                            ('Own', 'M'), True),
                           (None, 1, 1, None, ('Own', 'M'), False),
                           (('AttributeError',
                             "property 'p' of 'stores_and_deletes.<locals>.M' object has no setter"),
                            'p', 'own',
                            ('AttributeError',
                             "property 'p' of 'stores_and_deletes.<locals>.M' object has no deleter"),
                            'p', True),
                           (None, 'q', 'own', None, 'q', True), (None, 'both', None, None, 'both', False),
                           (None, 'both', None, None, 'both', False),
                           (('ValueError', '1'), ('C', 'M'), None, ('AttributeError', '__delete__'), ('C', 'M'),
                            False),
                           (None, 1, 1, None, ('C', 'M'), False),
                           (('AttributeError',
                             "property 'p' of 'stores_and_deletes.<locals>.M' object has no setter"),
                            'p', None,
                            ('AttributeError',
                             "property 'p' of 'stores_and_deletes.<locals>.M' object has no deleter"),
                            'p', False),
                           (None, 'q', None, None, 'q', False), (None, 'both', None, None, 'both', False)],
                          [('set', 'C', 1), ('delete', 'C'), ('q', 'C', 1), ('delete q', 'C'), ('set', 'C', 1),
                           ('delete', 'C'), ('set', 'C', 5), ('set', 'C', 6), ('delete', 'C'), ('delete', 'C'),
                           ('set', 'D', 1), ('delete', 'D'), ('q', 'D', 1), ('delete q', 'D'), ('set', 'D', 1),
                           ('delete', 'D'), ('set', 'D', 5), ('set', 'D', 6), ('delete', 'D'), ('delete', 'D'),
                           ('set', 'Own', 1), ('delete', 'Own'), ('q', 'Own', 1), ('delete q', 'Own'),
                           ('set', 'Own', 1), ('delete', 'Own'), ('set', 'Own', 5), ('set', 'Own', 6),
                           ('delete', 'Own'), ('delete', 'Own'), ('set', 'C', 1), ('delete', 'C'), ('q', 'C', 1),
                           ('delete q', 'C'), ('set', 'C', 1), ('delete', 'C'), ('set', 'C', 5), ('set', 'C', 6),
                           ('delete', 'C'), ('delete', 'C')]),
    'the_nearer_def': [(('own a', 1),
                       ('TypeError',
                        "the_nearer_def.<locals>.C.b() missing 1 required positional argument: 'x'"),
                       ('own b', 'C', 1), 'meta c',
                       (('own a', 1),
                        ('TypeError',
                         "the_nearer_def.<locals>.C.b() missing 1 required positional argument: 'x'"),
                        ('own b', 'C', 1), 'meta c')),
                      (('own a', 1),
                       ('TypeError',
                        "the_nearer_def.<locals>.C.b() missing 1 required positional argument: 'x'"),
                       ('own b', 'D', 1), 'meta c',
                       (('own a', 1),
                        ('TypeError',
                         "the_nearer_def.<locals>.C.b() missing 1 required positional argument: 'x'"),
                        ('own b', 'D', 1), 'meta c')),
                      (('own a', 1),
                       ('TypeError',
                        "the_nearer_def.<locals>.C.b() missing 1 required positional argument: 'x'"),
                       ('own b', 'C', 1), 'meta c',
                       (('own a', 1),
                        ('TypeError',
                         "the_nearer_def.<locals>.C.b() missing 1 required positional argument: 'x'"),
                        ('own b', 'C', 1), 'meta c'))],
    'keywords': (((('C', 1, (), {}), ('C', 2, (), {}), ('C', 2, (3,), {'x': 4}),
                  ('C', 5, (6,), {'y': 1})),
                 (('D', 1, (), {}), ('D', 2, (), {}), ('D', 2, (3,), {'x': 4}),
                  ('D', 5, (6,), {'y': 1}))),
                ((('new', 'C', (), {}), ('new', 'C', (2,), {}), ('new', 'C', (2, 3), {'x': 4}),
                  ('new', 'C', (5, 6), {'y': 1})),
                 (('new', 'D', (), {}), ('new', 'D', (2,), {}), ('new', 'D', (2, 3), {'x': 4}),
                  ('new', 'D', (5, 6), {'y': 1}))),
                (('called', (), {}), ('called', (2,), {}), ('called', (2, 3), {'x': 4}),
                 ('called', (5, 6), {'y': 1})),
                ('TypeError', "'int' object is not iterable")),
}


def mismatches():
    got = actual()
    return ['%s: %r is not %r' % (n, got[n], RESULTS[n]) for n in RESULTS if got[n] != RESULTS[n]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))
