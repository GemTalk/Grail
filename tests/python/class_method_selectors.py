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
every form; operators; property getter, setter and deleter, which compile
under private selectors (``___propSetter_p:'', ``___propDeleter_p'',
``____propDeleter_p:kw:''); @classmethod and @staticmethod in each arity,
private ones included; a PEP 695 class; a method-local class; and a class
nested in a class body.  A property setter's and deleter's frame is named
for the property, as CPython names it, though the selector is not.
"""

import sys
import traceback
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
    @staticmethod
    def __ps(a): return ('ps', a)
    @staticmethod
    def __ps0(): return 'ps0'
    @staticmethod
    def __psk(a, *, b=1): return ('psk', a, b)
    def callps(self): return (C.__ps(1), C.__ps0(), C.__psk(2, b=3), self.__ps(4))


def _frame():
    """The calling frame's name, as sys._getframe and a traceback see it."""
    f = sys._getframe(1)
    return (f.f_code.co_name, traceback.extract_stack(f)[-1].name)


class F:
    """A setter and a deleter that report their own frame."""
    @property
    def x(self): return _frame()
    @x.setter
    def x(self, v): self.fs = _frame()
    @x.deleter
    def x(self): self.fd = _frame()
    @property
    def y(self): return None
    @y.setter
    def y(self, v): raise KeyError(v)
    @y.deleter
    def y(self): raise KeyError('del')


def _raised_in(fn):
    """The innermost frame's name in the traceback of what fn raises."""
    try:
        fn()
    except KeyError as exc:
        return traceback.extract_tb(exc.__traceback__)[-1].name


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
        def q(self, v): self._q = (v, _frame())
        @q.deleter
        def q(self): self._q = ('qdel', _frame())
        @staticmethod
        def __ls(): return 'ls'
        def callls(self): return L.__ls()
    return L


class O:
    class N:
        def m(self): return 'Nm'
        def __np(self): return 'np'
        def np(self): return self.__np()
        @property
        def r(self): return self._r
        @r.setter
        def r(self, v): self._r = (v, _frame())
        @r.deleter
        def r(self): self._r = ('rdel', _frame())
        @classmethod
        def nc(cls): return ('nc', cls.__name__)
        @staticmethod
        def __ns(a): return ('ns', a)
        def callns(self): return O.N.__ns(5)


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
    got = l.q
    del l.q
    return (l.m(), l.lp(), L.lc(), got, l.q, l.callls())


def _frames():
    f = F()
    got = f.x
    f.x = 1
    del f.x

    def store(): f.y = 1

    def delete(): del f.y
    return (got, f.fs, f.fd, _raised_in(store), _raised_in(delete))


def _nested():
    n = O.N()
    n.r = 'r'
    got = n.r
    del n.r
    return (n.m(), n.np(), got, n._r, O.N.nc(), n.callns())


record('instance', lambda: (C().plain(), C().one(1), C().two(1, 2), C().dflt(),
                            C().dflt(a=5), C().star(1, k=2), C().kwonly(1, b=4),
                            C(7).x))
record('private', lambda: C().callpriv())
record('operators', lambda: (C() + C(), C() == C()))
record('property', _props)
record('classmethod', lambda: (C.cm(), C.cm1(1), C.cm2(1), C.cm2(1, b=4), C().callcmp()))
record('staticmethod', lambda: (C.sm0(), C.sm(1), C.sm2(1, 2), C.smk(1, b=2)))
record('private_static', lambda: C().callps())
record('frames', _frames)
record('nested', _nested)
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
    ('C', 'i', 'p'), ('C', 'i', '___propSetter_p:'), ('C', 'i', '___propDeleter_p'),
    ('C', 'c', 'cm'), ('C', 'c', 'cm1:'), ('C', 'c', '_cm2:kw:'), ('C', 'c', '_C__cmp:'),
    ('C', 'c', 'sm0'), ('C', 'c', 'sm:'), ('C', 'c', 'sm2:_:'), ('C', 'c', '_smk:kw:'),
    ('C', 'c', '_C__ps:'), ('C', 'c', '_C__ps0'), ('C', 'c', '__C__psk:kw:'), ('C', 'i', 'callps'),
    ('F', 'i', 'x'), ('F', 'i', '___propSetter_x:'), ('F', 'i', '___propDeleter_x'),
    ('F', 'i', '___propSetter_y:'), ('F', 'i', '___propDeleter_y'),
    ('E', 'i', 'p'), ('E', 'i', '___propSetter_p:'), ('E', 'i', '____propDeleter_p:kw:'),
    ('G', 'i', 'get:'), ('G', 'c', 'mk'), ('G', 'c', 's'),
    ('L', 'i', 'm'), ('L', 'i', '_L__lp'), ('L', 'i', 'lp'), ('L', 'c', '_lc:kw:'),
    ('L', 'i', 'q'), ('L', 'i', '___propSetter_q:'), ('L', 'i', '___propDeleter_q'),
    ('L', 'c', '_L__ls'),
    ('O.N', 'i', 'm'), ('O.N', 'i', '_N__np'), ('O.N', 'i', 'np'), ('O.N', 'i', 'r'),
    ('O.N', 'i', '___propSetter_r:'), ('O.N', 'i', '___propDeleter_r'), ('O.N', 'c', 'nc'),
    ('O.N', 'c', '_N__ns:'), ('O.N', 'i', 'callns'),
    ('T', 'i', 'test_a'),
]

# Companions compiled from text beside them, under selectors of their own: the
# keyword-call forwarders (a redirected accessor's too), and the public setter,
# which tells a store from the call ``c.p(v)'' before it runs the def.
TEXT_METHODS = [
    ('C', 'i', 'p:'), ('E', 'i', 'p:'), ('L', 'i', 'q:'),
    ('C', 'i', '____propDeleter_p:kw:'), ('C', 'i', '____propSetter_p:kw:'),
    ('C', 'i', '_plain:kw:'), ('C', 'i', '_one:kw:'), ('C', 'i', '__C__priv1:kw:'),
    ('C', 'c', '_cm1:kw:'), ('C', 'c', '__C__ps:kw:'),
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
    'method_local': "(9, 'lp', ('lc', 1), ('q', ('q', 'q')), ('qdel', ('q', 'q')), 'ls')",
    'private_static': "(('ps', 1), 'ps0', ('psk', 2, 3), ('ps', 4))",
    'frames': "(('x', 'x'), ('x', 'x'), ('x', 'x'), 'y', 'y')",
    'nested': "('Nm', 'np', ('r', ('r', 'r')), ('rdel', ('r', 'r')), ('nc', 'N'), ('ns', 5))",
    'testcase': "['test_a']",
}


if __name__ == '__main__':
    for k in sorted(EXPECTED):
        actual = r[k]
        print('%-14s %s %s' % (k, 'OK ' if actual == EXPECTED[k] else 'DIFF', actual))
