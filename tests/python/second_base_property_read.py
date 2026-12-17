"""A second base's property, read through the class, is that base's property.

    class P: pass

    class Q:
        @property
        def p(self): ...

    class R(P, Q): pass

    R.p         # answered the getter, a function; CPython answers Q.p

Grail copies a second base's methods onto the class, a property's getter among
them, and the read took the copy for an ordinary method.  Reads through an
instance were right.

Every expectation was measured against CPython 3.14.
"""

import inspect

RESULTS = {}


def check(name, fn, want):
    try:
        got = fn()
    except Exception as e:
        got = type(e).__name__ + ': ' + str(e)[:150]
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


class P:
    pass


class P1(P):
    pass


class P2(P1):
    pass


class Q0:
    @property
    def inherited(self):
        return 'inherited'


class Q(Q0):
    @property
    def p(self):
        """The value."""
        return self._p

    @p.setter
    def p(self, value):
        self._p = value

    @p.deleter
    def p(self):
        del self._p

    @property
    def read_only(self):
        return 'read only'

    def method(self):
        return 'method'


class R(P, Q):
    pass


class Deep(P2, Q):
    pass


class Sub(Deep):
    pass


class Own(Deep):
    @Deep.p.getter
    def p(self):
        return 'Own', self._p


def through_the_property(K):
    o = K()
    K.p.fset(o, 5)
    seen = [o.p, K.p.fget(o), K.p.__get__(o, K), K.read_only.__get__(o)]
    K.p.fdel(o)
    return seen + [hasattr(o, '_p')]


for K in (R, Deep, Sub):
    n = K.__name__
    check(n + ', is', lambda: (K.p is Q.p, K.read_only is Q.read_only, K.inherited is Q0.inherited), (True,) * 3)
    check(n + ', what it has', lambda: (type(K.p), K.p.__doc__, K.read_only.fset, callable(K.method)),
          (property, 'The value.', None, True))
    check(n + ', used', lambda: through_the_property(K), [5, 5, 5, 'read only', False])
    check(n + ', inspect', lambda: sorted((a.name, a.kind, a.defining_class.__name__)
                                          for a in inspect.classify_class_attrs(K)
                                          if a.name in ('p', 'read_only', 'inherited', 'method')),
          [('inherited', 'property', 'Q0'), ('method', 'method', 'Q'), ('p', 'property', 'Q'),
           ('read_only', 'property', 'Q')])


def extended():
    o = Own()
    o.p = 3
    return o.p, Own.p is Q.p


def patched():
    Deep.read_only = property(lambda self: 9)
    inside = Deep().read_only, Deep.read_only is Q.read_only
    del Deep.read_only
    return inside, Deep().read_only, Deep.read_only is Q.read_only


check('a getter of its own', extended, (('Own', 3), False))
check('replaced, and put back', patched, ((9, False), 'read only', True))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)
