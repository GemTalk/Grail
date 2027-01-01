"""del Cls.m where the class body defines m as a @staticmethod or @classmethod.

EXPECTED is CPython 3.14's: run this file under it to check.
"""
from unittest import mock

r = {}


def says(call, *args, **kw):
    try:
        return call(*args, **kw)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def keep(f):
    f.kept = True
    return f


class Base:
    @staticmethod
    def e(x=0):
        return ('Base.e', x)

    @classmethod
    def c(cls, x=0):
        return ('Base.c', cls.__name__, x)

    def d(self, x=0):
        return ('Base.d', x)


class Mid(Base):
    @staticmethod
    def e(x=0):
        return ('Mid.e', x)

    @classmethod
    def c(cls, x=0):
        return ('Mid.c', cls.__name__, x)

    def d(self, x=0):
        return ('Mid.d', x)

    @staticmethod
    def own(x, *rest, k=1):
        return ('own', x, rest, k)

    @classmethod
    def own_class(cls, x, y):
        return ('own_class', cls.__name__, x, y)

    @staticmethod
    def _own():
        return '_own'

    @staticmethod
    @keep
    def decorated():
        return 'decorated'

    def calls(self):
        return (self.e(1), self.c(1), self.d(1))

    @classmethod
    def class_calls(cls):
        return (cls.e(2), cls.c(2))


class Low(Mid):
    pass


class Side:
    pass


class Two(Side, Mid):
    pass


held = {name: getattr(Mid, name) for name in ('e', 'c', 'd', 'own', 'own_class', '_own', 'decorated')}
low = {name: getattr(Low, name) for name in ('e', 'c', 'd')}
bound = Mid().e, Mid().c
r['before'] = (Low.e(), Low.c(), Two.e(), Two.c(), Two.e is Mid.e, Mid().calls(), Two().calls(),
               Two.class_calls())
for name in ('e', 'c', 'd', 'own', 'own_class', '_own', 'decorated'):
    r['del ' + name] = (says(delattr, Mid, name), name in Mid.__dict__, hasattr(Mid, name),
                        hasattr(Mid(), name), name in dir(Mid), hasattr(Two, name))
    r['del %s again' % name] = says(delattr, Mid, name)
for cls in (Mid, Low, Two):
    n = cls.__name__
    r['calls of ' + n] = (cls.e(), cls.e(3), cls().e(4), cls.c(), cls.c(3), cls().c(x=4), cls().d(5))
    r['calls inside ' + n] = (cls().calls(), cls.class_calls())
    r['identity of ' + n] = (cls.e is Base.e, cls.d is Base.d, cls.c.__func__ is Base.c.__func__)
    r['missing on ' + n] = (says(lambda: cls.own(1)), says(lambda: cls().own(1)),
                            says(lambda: cls.own_class(1, 2)), says(lambda: cls.decorated()))
r['held before'] = (held['e'](1), held['c'](1), held['d'](Mid(), 1), held['own'](1, 2, k=3),
                    held['own_class'](1, 2), held['_own'](), held['decorated'](), held['decorated'].kept)
r['held of a subclass'] = (low['e'](1), low['c'](1), low['d'](Low(), 1))
r['held through an instance'] = (bound[0](1), bound[1](1))

# Given again after the delete, and deleted again.
Mid.e = staticmethod(lambda: 'new')
r['given again'] = (Mid.e(), Mid().e(), Low.e(), Two.e())
del Mid.e
r['and deleted again'] = (Mid.e(), Mid().e(), Low.e(), Two.e())


# #2655: a store over the def, then a delete.  In functions: a store on a class
# of an imported module's own is the session's, and deleting it deliberately
# uncovers the def (docs/Persistent_Modules_and_Classes.md, D3).
def stored_then_deleted():
    class V:
        @staticmethod
        def m():
            return 's'

        @classmethod
        def c(cls):
            return 'c'

        def d(self):
            return 'd'

    V.m = 1
    del V.m
    V.c = 1
    del V.c
    V.d = 1
    del V.d
    r['stored, then deleted'] = (hasattr(V, 'm'), hasattr(V, 'c'), hasattr(V, 'd'), says(lambda: V().m()))


def patched():
    class H:
        @staticmethod
        def s():
            return 1

        @classmethod
        def k(cls):
            return cls.__name__

    s = H.s
    with mock.patch.object(H, 's', lambda: 5), mock.patch.object(H, 'k', lambda *a: a):
        r['patched'] = (H.s(), H.k(), s())
    r['unpatched'] = (H.s(), H.k(), H().s(), H().k(), H.s is s)
    saved = H.__dict__['s']
    del H.s
    r['deleted'] = says(lambda: H.s())
    H.s = saved
    r['put back'] = (H.s(), H().s(), H.s is s)


stored_then_deleted()
patched()


class WithMeta(type):
    def m(cls):
        return 'meta'


class Made(metaclass=WithMeta):
    @staticmethod
    def m():
        return 'static'


r['over a metaclass method'] = Made.m()
del Made.m
r['back to the metaclass method'] = (Made.m(), says(delattr, Made, 'm'))
r['inherited'] = (says(delattr, Low, 'e'), says(delattr, Two, 'c'))

EXPECTED = {
    'before':
        (('Mid.e', 0), ('Mid.c', 'Low', 0), ('Mid.e', 0), ('Mid.c', 'Two', 0), True, (('Mid.e', 1), ('Mid.c', 'Mid', 1), ('Mid.d', 1)), (('Mid.e', 1), ('Mid.c', 'Two', 1), ('Mid.d', 1)), (('Mid.e', 2), ('Mid.c', 'Two', 2))),
    'del e':
        (None, False, True, True, True, True),
    'del e again':
        "AttributeError: type object 'Mid' has no attribute 'e'",
    'del c':
        (None, False, True, True, True, True),
    'del c again':
        "AttributeError: type object 'Mid' has no attribute 'c'",
    'del d':
        (None, False, True, True, True, True),
    'del d again':
        "AttributeError: type object 'Mid' has no attribute 'd'",
    'del own':
        (None, False, False, False, False, False),
    'del own again':
        "AttributeError: type object 'Mid' has no attribute 'own'",
    'del own_class':
        (None, False, False, False, False, False),
    'del own_class again':
        "AttributeError: type object 'Mid' has no attribute 'own_class'",
    'del _own':
        (None, False, False, False, False, False),
    'del _own again':
        "AttributeError: type object 'Mid' has no attribute '_own'",
    'del decorated':
        (None, False, False, False, False, False),
    'del decorated again':
        "AttributeError: type object 'Mid' has no attribute 'decorated'",
    'calls of Mid':
        (('Base.e', 0), ('Base.e', 3), ('Base.e', 4), ('Base.c', 'Mid', 0), ('Base.c', 'Mid', 3), ('Base.c', 'Mid', 4), ('Base.d', 5)),
    'calls inside Mid':
        ((('Base.e', 1), ('Base.c', 'Mid', 1), ('Base.d', 1)), (('Base.e', 2), ('Base.c', 'Mid', 2))),
    'identity of Mid':
        (True, True, True),
    'missing on Mid':
        ("AttributeError: type object 'Mid' has no attribute 'own'", "AttributeError: 'Mid' object has no attribute 'own'", "AttributeError: type object 'Mid' has no attribute 'own_class'", "AttributeError: type object 'Mid' has no attribute 'decorated'"),
    'calls of Low':
        (('Base.e', 0), ('Base.e', 3), ('Base.e', 4), ('Base.c', 'Low', 0), ('Base.c', 'Low', 3), ('Base.c', 'Low', 4), ('Base.d', 5)),
    'calls inside Low':
        ((('Base.e', 1), ('Base.c', 'Low', 1), ('Base.d', 1)), (('Base.e', 2), ('Base.c', 'Low', 2))),
    'identity of Low':
        (True, True, True),
    'missing on Low':
        ("AttributeError: type object 'Low' has no attribute 'own'", "AttributeError: 'Low' object has no attribute 'own'", "AttributeError: type object 'Low' has no attribute 'own_class'", "AttributeError: type object 'Low' has no attribute 'decorated'"),
    'calls of Two':
        (('Base.e', 0), ('Base.e', 3), ('Base.e', 4), ('Base.c', 'Two', 0), ('Base.c', 'Two', 3), ('Base.c', 'Two', 4), ('Base.d', 5)),
    'calls inside Two':
        ((('Base.e', 1), ('Base.c', 'Two', 1), ('Base.d', 1)), (('Base.e', 2), ('Base.c', 'Two', 2))),
    'identity of Two':
        (True, True, True),
    'missing on Two':
        ("AttributeError: type object 'Two' has no attribute 'own'", "AttributeError: 'Two' object has no attribute 'own'", "AttributeError: type object 'Two' has no attribute 'own_class'", "AttributeError: type object 'Two' has no attribute 'decorated'"),
    'held before':
        (('Mid.e', 1), ('Mid.c', 'Mid', 1), ('Mid.d', 1), ('own', 1, (2,), 3), ('own_class', 'Mid', 1, 2), '_own', 'decorated', True),
    'held of a subclass':
        (('Mid.e', 1), ('Mid.c', 'Low', 1), ('Mid.d', 1)),
    'held through an instance':
        (('Mid.e', 1), ('Mid.c', 'Mid', 1)),
    'given again':
        ('new', 'new', 'new', 'new'),
    'and deleted again':
        (('Base.e', 0), ('Base.e', 0), ('Base.e', 0), ('Base.e', 0)),
    'stored, then deleted':
        (False, False, False, "AttributeError: 'V' object has no attribute 'm'"),
    'patched':
        (5, (), 1),
    'unpatched':
        (1, 'H', 1, 'H', True),
    'deleted':
        "AttributeError: type object 'H' has no attribute 's'",
    'put back':
        (1, 1, True),
    'over a metaclass method':
        'static',
    'back to the metaclass method':
        ('meta', "AttributeError: type object 'Made' has no attribute 'm'"),
    'inherited':
        ("AttributeError: type object 'Low' has no attribute 'e'", "AttributeError: type object 'Two' has no attribute 'c'"),
}


def mismatches():
    return [(k, r.get(k, 'missing'), EXPECTED.get(k, 'unexpected'))
            for k in {**EXPECTED, **r} if k not in r or k not in EXPECTED or r[k] != EXPECTED[k]]


if __name__ == '__main__':
    bad = {k: (got, want) for k, got, want in mismatches()}
    for name in EXPECTED:
        if name in bad:
            print('FAIL', name, 'got %r, want %r' % bad[name])
        else:
            print('OK  ', name)
