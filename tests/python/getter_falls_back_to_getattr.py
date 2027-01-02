"""An AttributeError raised by a getter, a property's or any other __get__, hands
the read to __getattr__, and to the metaclass's for a read off the class.
"""

import functools


def outcome(f, *args):
    try:
        return f(*args)
    except Exception as e:
        return type(e).__name__, str(e)


class Raises:
    def __get__(self, o, cls):
        raise AttributeError('get')


class RaisesData(Raises):
    def __set__(self, o, v):
        pass


class Hooked:
    def __getattr__(self, n):
        return 'hook ' + n

    @property
    def p(self):
        raise AttributeError('p')

    @functools.cached_property
    def c(self):
        raise AttributeError('c')

    q = property(lambda self: self.__dict__['missing'].nope)
    r = property(lambda self: vars(self).nope)
    unreadable = property()
    d = Raises()
    dd = RaisesData()

    def inside(self):
        return self.p, self.c, self.d, self.dd


class Meta(type):
    def __getattr__(cls, n):
        return 'meta ' + n


class Stored(metaclass=Meta):
    __getattr__ = Hooked.__getattr__


Stored.late = Raises()
Stored.latest = property(Hooked.p.fget)


NAMES = ['p', 'c', 'r', 'unreadable', 'd', 'dd', 'nowhere']


def reads(o):
    return [outcome(getattr, o, n) for n in NAMES]


def each_kind():
    o = Hooked()
    return reads(o), reads(o)


def written_out():
    o = Hooked()
    return [(o.p, o.c, o.r, o.unreadable, o.d, o.dd, o.inside()) for _ in range(3)]


def subclasses():
    class Slots(Hooked):
        __slots__ = ('s', )

    class List(Hooked, list):
        pass

    class Int(int):
        __getattr__ = Hooked.__getattr__
        p = Hooked.p
        d = Raises()

    class Error(Exception):
        __getattr__ = Hooked.__getattr__
        p = Hooked.p
        d = Raises()

    return (reads(Slots()), Slots().s, reads(List()), [(Int(3).p, Int(3).d) for _ in range(2)],
            [(Error().p, Error().d) for _ in range(2)])


def other_errors():
    class C(Hooked):
        @property
        def key(self):
            return {}['k']

        @property
        def sub(self):
            raise type('Mine', (AttributeError, ), {})('mine')

    o = C()
    return [(outcome(lambda: o.key), o.sub, outcome(getattr, o, 'q')) for _ in range(2)]


def no_hook():
    class C:
        p = Hooked.p
        c = Hooked.c
        d = Raises()

    o = C()
    return [(outcome(lambda: o.p), outcome(lambda: o.d), hasattr(o, 'p'), getattr(o, 'd', 0))
            for _ in range(2)]


def hook_raises():
    class C:
        p = Hooked.p
        d = Raises()

        def __getattr__(self, n):
            raise AttributeError('no ' + n)

    o = C()
    return [(outcome(lambda: o.p), outcome(lambda: o.d), hasattr(o, 'p'), getattr(o, 'd', 0))
            for _ in range(2)]


def hook_comes_and_goes():
    class C:
        p = Hooked.p

    class D(C):
        pass

    o = D()
    first = [outcome(lambda: o.p) for _ in range(2)]
    C.__getattr__ = lambda self, n: 'late ' + n
    second = [outcome(lambda: o.p) for _ in range(2)]
    D.__getattr__ = lambda self, n: 'nearer ' + n
    third = [outcome(lambda: o.p) for _ in range(2)]
    del C.__getattr__, D.__getattr__
    return first, second, third, [outcome(lambda: o.p) for _ in range(2)]


def stored_later():
    class C:
        __getattr__ = Hooked.__getattr__

    o = C()
    first = o.x
    C.x = property(Hooked.p.fget)
    second = o.x
    C.x = RaisesData()
    return first, second, o.x


def explicit():
    o = Hooked()
    o.p
    return [[outcome(object.__getattribute__, o, n) for n in NAMES] for _ in range(2)]


def own_getattribute():
    class C(Hooked):
        def __getattribute__(self, n):
            if n == 'z':
                raise AttributeError('z')
            return super().__getattribute__(n)

    o = C()
    return reads(o), o.z, outcome(Hooked.__getattribute__, o, 'p')


def side_effects():
    log = []

    class C:
        @property
        def p(self):
            log.append('getter')
            try:
                raise AttributeError('p')
            finally:
                log.append('left')

        def __getattr__(self, n):
            log.append('hook')
            return n

    o = C()
    o.p
    o.p
    return log


def deep():
    class C:
        def __init__(self, n):
            self.n = n

        def __getattr__(self, n):
            return 0

        @property
        def depth(self):
            if self.n == 0:
                raise AttributeError('bottom')
            return 1 + C(self.n - 1).depth

    return C(3).depth, C(200).depth


def metaclass():
    class M(type):
        def __getattr__(cls, n):
            return 'meta ' + n

        p = Hooked.p

        @property
        def own(cls):
            raise AttributeError('own')

        md = RaisesData()
        mn = Raises()

    class K(metaclass=M):
        d = Raises()

    class L(K):
        pass

    L.late = Raises()
    return [[outcome(getattr, k, n) for n in ('p', 'own', 'md', 'mn', 'd', 'late', 'nowhere')]
            for k in (K, L, K, L)], K.p, K.d, outcome(lambda: K().d)


def stored_at_module_level():
    return [(Stored.late, Stored().late, type(Stored.latest).__name__, Stored().latest)
            for _ in range(2)]


CHECKS = [each_kind, written_out, subclasses, other_errors, no_hook, hook_raises,
          hook_comes_and_goes, stored_later, explicit, own_getattribute, side_effects,
          deep, metaclass, stored_at_module_level]


def actual():
    return {f.__name__: outcome(f) for f in CHECKS}


RESULTS = {
    'each_kind': (['hook p', 'hook c', 'hook r', 'hook unreadable', 'hook d', 'hook dd', 'hook nowhere'],
                 ['hook p', 'hook c', 'hook r', 'hook unreadable', 'hook d', 'hook dd', 'hook nowhere']),
    'written_out': [('hook p', 'hook c', 'hook r', 'hook unreadable', 'hook d', 'hook dd',
                    ('hook p', 'hook c', 'hook d', 'hook dd')),
                   ('hook p', 'hook c', 'hook r', 'hook unreadable', 'hook d', 'hook dd',
                    ('hook p', 'hook c', 'hook d', 'hook dd')),
                   ('hook p', 'hook c', 'hook r', 'hook unreadable', 'hook d', 'hook dd',
                    ('hook p', 'hook c', 'hook d', 'hook dd'))],
    'subclasses': (['hook p', 'hook c', 'hook r', 'hook unreadable', 'hook d', 'hook dd', 'hook nowhere'],
                  'hook s',
                  ['hook p', 'hook c', 'hook r', 'hook unreadable', 'hook d', 'hook dd', 'hook nowhere'],
                  [('hook p', 'hook d'), ('hook p', 'hook d')],
                  [('hook p', 'hook d'), ('hook p', 'hook d')]),
    'other_errors': [(('KeyError', "'k'"), 'hook sub', ('KeyError', "'missing'")),
                    (('KeyError', "'k'"), 'hook sub', ('KeyError', "'missing'"))],
    'no_hook': [(('AttributeError', 'p'), ('AttributeError', 'get'), False, 0),
               (('AttributeError', 'p'), ('AttributeError', 'get'), False, 0)],
    'hook_raises': [(('AttributeError', 'no p'), ('AttributeError', 'no d'), False, 0),
                   (('AttributeError', 'no p'), ('AttributeError', 'no d'), False, 0)],
    'hook_comes_and_goes': ([('AttributeError', 'p'), ('AttributeError', 'p')], ['late p', 'late p'],
                           ['nearer p', 'nearer p'], [('AttributeError', 'p'), ('AttributeError', 'p')]),
    'stored_later': ('hook x', 'hook x', 'hook x'),
    'explicit': [[('AttributeError', 'p'), ('AttributeError', 'c'),
                 ('AttributeError', "'dict' object has no attribute 'nope'"),
                 ('AttributeError', "property 'unreadable' of 'Hooked' object has no getter"),
                 ('AttributeError', 'get'), ('AttributeError', 'get'),
                 ('AttributeError', "'Hooked' object has no attribute 'nowhere'")],
                [('AttributeError', 'p'), ('AttributeError', 'c'),
                 ('AttributeError', "'dict' object has no attribute 'nope'"),
                 ('AttributeError', "property 'unreadable' of 'Hooked' object has no getter"),
                 ('AttributeError', 'get'), ('AttributeError', 'get'),
                 ('AttributeError', "'Hooked' object has no attribute 'nowhere'")]],
    'own_getattribute': (['hook p', 'hook c', 'hook r', 'hook unreadable', 'hook d', 'hook dd', 'hook nowhere'],
                        'hook z', ('AttributeError', 'p')),
    'side_effects': ['getter', 'left', 'hook', 'getter', 'left', 'hook'],
    'deep': (3, 200),
    'metaclass': ([['meta p', 'meta own', 'meta md', 'meta mn', 'meta d', 'meta late', 'meta nowhere'],
                  ['meta p', 'meta own', 'meta md', 'meta mn', 'meta d', 'meta late', 'meta nowhere'],
                  ['meta p', 'meta own', 'meta md', 'meta mn', 'meta d', 'meta late', 'meta nowhere'],
                  ['meta p', 'meta own', 'meta md', 'meta mn', 'meta d', 'meta late', 'meta nowhere']],
                 'meta p', 'meta d', ('AttributeError', 'get')),
    'stored_at_module_level': [('meta late', 'hook late', 'property', 'hook latest'),
                              ('meta late', 'hook late', 'property', 'hook latest')],
}


def mismatches():
    got = actual()
    return ['%s: %r is not %r' % (n, got[n], RESULTS[n]) for n in RESULTS if got[n] != RESULTS[n]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))
