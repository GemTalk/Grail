"""Fixture: the selectors class-body methods compile under, one shape per head.

ClassDefAst keys each class-body method's IR install by the selector it carries
beside the method's source (P4.5); that selector is answered from the def
(FunctionDefAst >> ___methodSourceSelector___ / ___moduleMethodSourceSelector___),
no longer parsed off the generated text.  A carried selector that drifts from
the one the source compiles under is not an error anywhere: the lookup misses
and the method silently compiles from text.  ClassMethodSelectorsIRTestCase
therefore loads this file with the IR seam forced on and checks that every
method named in IR_METHODS was installed through IR, that every companion in
TEXT_METHODS exists, and that the values agree with the EXPECTED table
(measured under CPython 3.14 -- run this file directly) on both arms.

The heads covered: unary, keyword and ``_:'' arities; varargs ``_m:kw:''
(defaults, *args/**kwargs, keyword-only, __init__); private (mangled) names in
every form; operators; property getter and setter; @classmethod and
@staticmethod in each arity; a PEP 695 class; and a method-local class.
"""

import unittest

r = {}


def record(key, fn):
    try:
        r[key] = repr(fn())
    except Exception as exc:
        r[key] = '%s: %s' % (type(exc).__name__, exc)


class C:
    def plain(self): return 'plain'
    def one(self, a): return ('one', a)
    def two(self, a, b): return ('two', a, b)
    def dflt(self, a=1): return ('dflt', a)
    def star(self, *a, **k): return ('star', a, k)
    def kwonly(self, a, *, b=2): return ('kwonly', a, b)
    def __init__(self, x=0): self.x = x
    def __priv(self): return 'priv'
    def __priv1(self, a): return ('priv1', a)
    def __priv2(self, a, b=2): return ('priv2', a, b)
    def callpriv(self): return (self.__priv(), self.__priv1(0), self.__priv2(1))
    def __add__(self, o): return 'add'
    def __eq__(self, o): return self is o
    __hash__ = object.__hash__
    @property
    def p(self): return self._p
    @p.setter
    def p(self, v): self._p = v
    @p.deleter
    def p(self): self._p = 'deleted'
    @classmethod
    def cm(cls): return ('cm', cls.__name__)
    @classmethod
    def cm1(cls, a): return ('cm1', a)
    @classmethod
    def cm2(cls, a, b=3): return ('cm2', a, b)
    @classmethod
    def __cmp(cls, a): return ('cmp', a)
    def callcmp(self): return self.__cmp(5)
    @staticmethod
    def sm0(): return 'sm0'
    @staticmethod
    def sm(a): return ('sm', a)
    @staticmethod
    def sm2(a, b): return ('sm2', a, b)
    @staticmethod
    def smk(a, *, b=1): return ('smk', a, b)


class E:
    """A deleter with a default compiles varargs, so its redirect is the
    ``____propDeleter_p:kw:'' form."""
    @property
    def p(self): return 'Ep'
    @p.setter
    def p(self, v): self._ep = v
    @p.deleter
    def p(self, extra=None): self._ep = 'edel'


class G[T]:
    def get(self, x: T) -> T: return x
    @classmethod
    def mk(cls): return cls()
    @staticmethod
    def s(): return 'Gs'


def outer(n):
    class L:
        def m(self): return n
        def __lp(self): return 'lp'
        def lp(self): return self.__lp()
        @classmethod
        def lc(cls, a=1): return ('lc', a)
        @property
        def q(self): return self._q
        @q.setter
        def q(self, v): self._q = v
    return L


class T(unittest.TestCase):
    def test_a(self): pass


L = outer(9)


def _props():
    c = C()
    c.p = 3
    got = c.p
    del c.p
    e = E()
    e.p = 6
    eg = (e.p, e._ep)
    del e.p
    return (got, c._p, eg, e._ep)


def _local():
    l = L()
    l.q = 'q'
    return (l.m(), l.lp(), L.lc(), l.q)


record('instance', lambda: (C().plain(), C().one(1), C().two(1, 2), C().dflt(),
                            C().dflt(a=5), C().star(1, k=2), C().kwonly(1, b=4),
                            C(7).x))
record('private', lambda: C().callpriv())
record('operators', lambda: (C() + C(), C() == C()))
record('property', _props)
record('classmethod', lambda: (C.cm(), C.cm1(1), C.cm2(1), C.cm2(1, b=4), C().callcmp()))
record('staticmethod', lambda: (C.sm0(), C.sm(1), C.sm2(1, 2), C.smk(1, b=2)))
record('pep695', lambda: (G[int]().get(3), type(G.mk()).__name__, G.s()))
record('method_local', _local)
record('testcase', lambda: unittest.TestLoader().getTestCaseNames(T))


# Each method's selector, by (class, side), that the IR seam must install
# through IR: one per head above.
IR_METHODS = [
    ('C', 'i', 'plain'), ('C', 'i', 'one:'), ('C', 'i', 'two:_:'),
    ('C', 'i', '_dflt:kw:'), ('C', 'i', '_star:kw:'), ('C', 'i', '_kwonly:kw:'),
    ('C', 'i', '___init__:kw:'),
    ('C', 'i', '_C__priv'), ('C', 'i', '_C__priv1:'), ('C', 'i', '__C__priv2:kw:'),
    ('C', 'i', 'callpriv'), ('C', 'i', '__add__:'), ('C', 'i', '__eq__:'),
    ('C', 'i', 'p'), ('C', 'i', '___propSetter_p:'),
    ('C', 'c', 'cm'), ('C', 'c', 'cm1:'), ('C', 'c', '_cm2:kw:'), ('C', 'c', '_C__cmp:'),
    ('C', 'c', 'sm0'), ('C', 'c', 'sm:'), ('C', 'c', 'sm2:_:'), ('C', 'c', '_smk:kw:'),
    ('E', 'i', 'p'), ('E', 'i', '___propSetter_p:'),
    ('G', 'i', 'get:'), ('G', 'c', 'mk'), ('G', 'c', 's'),
    ('L', 'i', 'm'), ('L', 'i', '_L__lp'), ('L', 'i', 'lp'), ('L', 'c', '_lc:kw:'),
    ('L', 'i', 'q'), ('L', 'i', '___propSetter_q:'),
    ('T', 'i', 'test_a'),
]

# Companions compiled from text beside them, under selectors of their own: a
# redirected deleter in both forms, the keyword-call forwarders, and the public
# setter, which tells a store from the call ``c.p(v)'' before it runs the def.
TEXT_METHODS = [
    ('C', 'i', 'p:'), ('E', 'i', 'p:'), ('L', 'i', 'q:'),
    ('C', 'i', '___propDeleter_p'), ('E', 'i', '____propDeleter_p:kw:'),
    ('C', 'i', '_plain:kw:'), ('C', 'i', '_one:kw:'), ('C', 'i', '__C__priv1:kw:'),
    ('C', 'c', '_cm1:kw:'),
]

EXPECTED = {
    'instance': "('plain', ('one', 1), ('two', 1, 2), ('dflt', 1), ('dflt', 5), "
                "('star', (1,), {'k': 2}), ('kwonly', 1, 4), 7)",
    'private': "('priv', ('priv1', 0), ('priv2', 1, 2))",
    'operators': "('add', False)",
    'property': "(3, 'deleted', ('Ep', 6), 'edel')",
    'classmethod': "(('cm', 'C'), ('cm1', 1), ('cm2', 1, 3), ('cm2', 1, 4), ('cmp', 5))",
    'staticmethod': "('sm0', ('sm', 1), ('sm2', 1, 2), ('smk', 1, 2))",
    'pep695': "(3, 'G', 'Gs')",
    'method_local': "(9, 'lp', ('lc', 1), 'q')",
    'testcase': "['test_a']",
}


if __name__ == '__main__':
    for k in sorted(EXPECTED):
        actual = r[k]
        print('%-14s %s %s' % (k, 'OK ' if actual == EXPECTED[k] else 'DIFF', actual))
