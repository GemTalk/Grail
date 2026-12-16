"""Fixture: class bodies that define one name more than once.

CPython's class namespace keeps a name's LAST binding.  Grail compiles every
class-body def to a method after the body has run, so when two defs compile to
the same selector only the last ever decides what the class holds.  ClassDefAst
emits exactly that source (P4.6 decision D2): the last source carrying a
selector some def registered for an IR build is the only one emitted -- through
IR when it is that def's own method, from text when it is a keyword companion
-- and the earlier registrations are released.  Before, the FIRST source found
the registration the last def had overwritten and the second compiled from text
over it: the right method, from text.

RedefinedClassDefsIRTestCase loads this file with the IR seam forced on and
checks that each method in IR_METHODS carries a def id and was built from the
LAST def (its Python source holds the marker in IR_MARKERS), that the
companions in TEXT_METHODS are there, and that both arms give the EXPECTED
values (measured under CPython 3.14 -- run this file directly).

Each first/last combination, on both sides, at module level and in a
method-local class:

  registered, then registered   f, spam (getter), spam (setter), c, s, y
  registered, then text         _g:kw: (the second g's keyword companion), _m:kw:
  text, then registered         _h:kw: (the first h's companion, then the
                                second h's own varargs method), _k:kw:

``h(1)'' and ``k(1)'' are left out: the FIRST def's fixed-arity method ``h:''
survives the second, varargs def on both arms (ISSUE-redefined-def-other-selector).
So is a @staticmethod redefined as a @classmethod: the class side emits every
@classmethod before every @staticmethod, so the static one wins.
"""

r = {}


def record(key, fn):
    try:
        r[key] = repr(fn())
    except Exception as exc:
        r[key] = '%s: %s' % (type(exc).__name__, exc)


class R:
    def f(self): return 'f1'
    def f(self): return 'f2'

    def g(self, a, b=1): return ('g1', a, b)
    def g(self, a): return ('g2', a)

    def h(self, a): return ('h1', a)
    def h(self, a, b=1): return ('h2', a, b)

    @property
    def spam(self): return 'spam1'
    @spam.getter
    def spam(self): return 'spam2'
    @spam.setter
    def spam(self, v): self._s = ('set1', v)
    @spam.setter
    def spam(self, v): self._s = ('set2', v)

    @classmethod
    def c(cls): return ('c1', cls.__name__)
    @classmethod
    def c(cls): return ('c2', cls.__name__)

    @staticmethod
    def s(): return 's1'
    @staticmethod
    def s(): return 's2'

    @classmethod
    def y(cls): return 'y-class'
    @staticmethod
    def y(): return 'y-static'

    @classmethod
    def k(cls, a): return ('k1', a)
    @classmethod
    def k(cls, a, b=1): return ('k2', a, b)

    @classmethod
    def m(cls, a, b=1): return ('m1', a, b)
    @classmethod
    def m(cls, a): return ('m2', a)


def make_local(tag):
    class L:
        def f(self): return ('Lf1', tag)
        def f(self): return ('Lf2', tag)

        def g(self, a, b=1): return ('Lg1', a, b)
        def g(self, a): return ('Lg2', a)

        def h(self, a): return ('Lh1', a)
        def h(self, a, b=1): return ('Lh2', a, b)

        @property
        def spam(self): return 'Lspam1'
        @spam.getter
        def spam(self): return 'Lspam2'

        @classmethod
        def c(cls): return 'Lc1'
        @classmethod
        def c(cls): return 'Lc2'

        @staticmethod
        def s(): return 'Ls1'
        @staticmethod
        def s(): return 'Ls2'

        @classmethod
        def k(cls, a): return ('Lk1', a)
        @classmethod
        def k(cls, a, b=1): return ('Lk2', a, b)
    return L


L = make_local('a')


def _spam(o):
    o.spam = 5
    return (o.spam, o._s)


record('instance', lambda: (R().f(), R().g(1), R().h(1, b=2), R().h(a=3)))
record('companion_last', lambda: R().g(1, b=2))
record('property', lambda: _spam(R()))
record('classmethod', lambda: (R.c(), R().c(), R.k(1, b=2), R.k(a=4), R.m(1)))
record('classmethod_companion_last', lambda: R.m(1, b=2))
record('staticmethod', lambda: (R.s(), R().s(), R.y(), R().y()))
record('method_local', lambda: (L().f(), L().g(1), L().h(1, b=2), L().spam,
                                L.c(), L.s(), L.k(1, b=2)))
record('method_local_again', lambda: (make_local('b')().f(), make_local('c').k(a=1)))
record('method_local_companion_last', lambda: L().g(1, b=2))


# (class, side, selector): installed through IR from the LAST def, whose
# Python source holds IR_MARKERS[selector-key].
IR_METHODS = [
    ('R', 'i', 'f', "'f2'"), ('R', 'i', '_h:kw:', "'h2'"),
    ('R', 'i', 'spam', "'spam2'"), ('R', 'i', '___propSetter_spam:', "'set2'"),
    ('R', 'c', 'c', "'c2'"), ('R', 'c', 's', "'s2'"), ('R', 'c', 'y', "'y-static'"),
    ('R', 'c', '_k:kw:', "'k2'"), ('R', 'c', 'm:', "'m2'"), ('R', 'i', 'g:', "'g2'"),
    ('L', 'i', 'f', "'Lf2'"), ('L', 'i', '_h:kw:', "'Lh2'"), ('L', 'i', 'g:', "'Lg2'"),
    ('L', 'i', 'spam', "'Lspam2'"), ('L', 'c', 'c', "'Lc2'"), ('L', 'c', 's', "'Ls2'"),
    ('L', 'c', '_k:kw:', "'Lk2'"),
]

# The keyword companions that come LAST for their selector, and a property's
# public setter: compiled from text.
TEXT_METHODS = [
    ('R', 'i', '_g:kw:'), ('R', 'c', '_m:kw:'), ('L', 'i', '_g:kw:'), ('R', 'i', 'spam:'),
]

EXPECTED = {
    'instance': "('f2', ('g2', 1), ('h2', 1, 2), ('h2', 3, 1))",
    'companion_last': "TypeError: R.g() got an unexpected keyword argument 'b'",
    'property': "('spam2', ('set2', 5))",
    'classmethod': "(('c2', 'R'), ('c2', 'R'), ('k2', 1, 2), ('k2', 4, 1), ('m2', 1))",
    'classmethod_companion_last': "TypeError: R.m() got an unexpected keyword argument 'b'",
    'staticmethod': "('s2', 's2', 'y-static', 'y-static')",
    'method_local': "(('Lf2', 'a'), ('Lg2', 1), ('Lh2', 1, 2), 'Lspam2', 'Lc2', 'Ls2', ('Lk2', 1, 2))",
    'method_local_again': "(('Lf2', 'b'), ('Lk2', 1, 1))",
    'method_local_companion_last': "TypeError: make_local.<locals>.L.g() got an unexpected keyword argument 'b'",
}


if __name__ == '__main__':
    for k in sorted(EXPECTED):
        actual = r[k]
        print('%-28s %s %s' % (k, 'OK ' if actual == EXPECTED[k] else 'DIFF', actual))
