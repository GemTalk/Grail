"""``del C.k'' of a @classmethod or @staticmethod (#2616), and a
__getattribute__ assigned to a metaclass (#4009).  ``RESULTS'' is CPython 3.14's.
"""


def look(f):
    try:
        return f()
    except (AttributeError, TypeError) as e:
        return '%s: %s' % (type(e).__name__, e)


def deleted():
    class C:
        @classmethod
        def k(cls, a=1):
            return (cls.__name__, a)

        @staticmethod
        def s(a):
            return ('s', a)

        def m(self):
            return 'm'

    class D(C):
        pass
    o, d = C(), D()
    out = [C.k(), C.s(2), o.k(3), D.k(), d.s(4)]
    del C.k
    del C.s
    out += [look(f) for f in (
        lambda: C.k, lambda: o.k, lambda: D.k, lambda: d.k, lambda: C.k(), lambda: o.k(2),
        lambda: D.k(a=3), lambda: C.s(1), lambda: o.s(1), lambda: d.s(1), lambda: o.m())]
    return out + [hasattr(C, 'k'), hasattr(o, 's'), sorted(n for n in C.__dict__ if n[0] != '_')]


def deleted_twice():
    class C:
        @classmethod
        def k(cls):
            return 1
    del C.k

    def again():
        del C.k
    out = [look(again)]

    class D(C):
        pass

    def inherited():
        del D.m
    C.m = classmethod(lambda cls: cls.__name__)
    return out + [look(inherited), D.m()]


def base_shows_through():
    class A:
        @classmethod
        def k(cls, a=1):
            return ('A.k', cls.__name__, a)

        @staticmethod
        def s():
            return 'A.s'

        def m(self):
            return 'A.m'

    class C(A):
        @classmethod
        def k(cls, a=1):
            return ('C.k', cls.__name__, a)

        @staticmethod
        def s():
            return 'C.s'

        @classmethod
        def m(cls):
            return 'C.m'

    class D(C):
        pass
    o, d = C(), D()
    out = [C.k(), D.k(), o.k(2), C.s(), d.s(), o.m(), C.m()]
    del C.k, C.s, C.m
    return out + [C.k(), D.k(), o.k(2), d.k(a=5), C.s(), d.s(), o.m(), d.m(), C.m(o)]


def handles_keep_theirs():
    class A:
        @classmethod
        def k(cls, a=1):
            return ('A.k', cls.__name__, a)

    class C(A):
        @classmethod
        def k(cls, a=1):
            return ('C.k', cls.__name__, a)

        @staticmethod
        def s():
            return 'C.s'
    o = C()
    f, g, h, i = C.k, o.k, C.s, o.s
    out = [f(), g(2), h(), i()]
    del C.k, C.s
    return out + [f(), g(2), h(), i(), C.k()]


def assigned_after():
    class C:
        @classmethod
        def k(cls):
            return 'def'
    o = C()
    del C.k
    C.k = classmethod(lambda cls: 'new ' + cls.__name__)
    out = [C.k(), o.k()]
    del C.k
    out.append(look(lambda: C.k))
    C.k = 5
    return out + [C.k, o.k]


def over_a_store():
    class C:
        @classmethod
        def k(cls):
            return 'def'
    C.k = staticmethod(lambda: 'stored')
    out = [C.k(), C().k()]
    del C.k
    return out + [look(lambda: C.k), look(lambda: C().k())]


def of_two_bases():
    class A:
        pass

    class B:
        @classmethod
        def k(cls):
            return 'B.k ' + cls.__name__

    class E(B):
        @classmethod
        def k(cls):
            return 'E.k ' + cls.__name__

    class C(A, E):
        pass
    o = C()
    out = [C.k(), o.k()]
    del E.k
    out += [C.k(), o.k()]
    del B.k
    return out + [look(lambda: C.k()), look(lambda: o.k())]


def called_from_inside():
    class C:
        @classmethod
        def k(cls):
            return 'C.k'

        def call(self):
            return self.k()

        @classmethod
        def ccall(cls):
            return cls.k()
    o = C()
    out = [o.call(), C.ccall()]
    del C.k
    out += [look(o.call), look(C.ccall)]
    o.k = lambda: 'own'
    return out + [o.call(), look(C.ccall)]


def abstract():
    import abc

    class A(abc.ABC):
        @classmethod
        @abc.abstractmethod
        def k(cls):
            pass
    out = [look(A)]
    del A.k
    abc.update_abstractmethods(A)
    return out + [hasattr(A, 'k'), type(A()).__name__]


def hook_on_a_metaclass():
    class Meta(type):
        pass

    class C(metaclass=Meta):
        x = 1

        def m(self):
            return 'C.m'

    class D(C):
        pass
    out = [C.x, C().m()]
    Meta.__getattribute__ = lambda cls, name: 'hook ' + name
    out += [C.m, C.x, D.x, C.nothing, C().m(), C().x]
    del Meta.__getattribute__
    return out + [C.x, D.x, look(lambda: C.nothing)]


def hook_that_asks_type():
    class Meta(type):
        pass

    class Sub(Meta):
        pass

    class C(metaclass=Sub):
        x = 1
    seen = []

    def hook(cls, name):
        seen.append(name)
        return type.__getattribute__(cls, name)
    Meta.__getattribute__ = hook
    out = [C.x, look(lambda: C.y)]
    Sub.__getattr__ = lambda cls, name: 'missing ' + name
    out.append(C.z)
    Sub.__getattribute__ = lambda cls, name: 'sub ' + name
    return out + [C.x, seen]


RESULTS = {
    'deleted': [('C', 1), ('s', 2), ('C', 3), ('D', 1), ('s', 4),
               "AttributeError: type object 'C' has no attribute 'k'",
               "AttributeError: 'C' object has no attribute 'k'",
               "AttributeError: type object 'D' has no attribute 'k'",
               "AttributeError: 'D' object has no attribute 'k'",
               "AttributeError: type object 'C' has no attribute 'k'",
               "AttributeError: 'C' object has no attribute 'k'",
               "AttributeError: type object 'D' has no attribute 'k'",
               "AttributeError: type object 'C' has no attribute 's'",
               "AttributeError: 'C' object has no attribute 's'",
               "AttributeError: 'D' object has no attribute 's'", 'm', False, False, ['m']],
    'deleted_twice': ["AttributeError: type object 'C' has no attribute 'k'",
                     "AttributeError: type object 'D' has no attribute 'm'", 'D'],
    'base_shows_through': [('C.k', 'C', 1), ('C.k', 'D', 1), ('C.k', 'C', 2), 'C.s', 'C.s', 'C.m', 'C.m',
                          ('A.k', 'C', 1), ('A.k', 'D', 1), ('A.k', 'C', 2), ('A.k', 'D', 5), 'A.s', 'A.s',
                          'A.m', 'A.m', 'A.m'],
    'handles_keep_theirs': [('C.k', 'C', 1), ('C.k', 'C', 2), 'C.s', 'C.s', ('C.k', 'C', 1), ('C.k', 'C', 2),
                           'C.s', 'C.s', ('A.k', 'C', 1)],
    'assigned_after': ['new C', 'new C', "AttributeError: type object 'C' has no attribute 'k'", 5, 5],
    'over_a_store': ['stored', 'stored', "AttributeError: type object 'C' has no attribute 'k'",
                    "AttributeError: 'C' object has no attribute 'k'"],
    'of_two_bases': ['E.k C', 'E.k C', 'B.k C', 'B.k C',
                    "AttributeError: type object 'C' has no attribute 'k'",
                    "AttributeError: 'C' object has no attribute 'k'"],
    'called_from_inside': ['C.k', 'C.k', "AttributeError: 'C' object has no attribute 'k'",
                          "AttributeError: type object 'C' has no attribute 'k'", 'own',
                          "AttributeError: type object 'C' has no attribute 'k'"],
    'abstract': ["TypeError: Can't instantiate abstract class A without an implementation for abstract "
                "method 'k'",
                False, 'A'],
    'hook_on_a_metaclass': [1, 'C.m', 'hook m', 'hook x', 'hook x', 'hook nothing', 'C.m', 1, 1, 1,
                           "AttributeError: type object 'C' has no attribute 'nothing'"],
    'hook_that_asks_type': [1, "AttributeError: type object 'C' has no attribute 'y'", 'missing z', 'sub x',
                           ['x', 'y', 'z']],
}


def actual():
    return {f.__name__: f() for f in (
        deleted, deleted_twice, base_shows_through, handles_keep_theirs, assigned_after,
        over_a_store, of_two_bases, called_from_inside, abstract, hook_on_a_metaclass,
        hook_that_asks_type)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))
