"""A class listed before int, float or complex, and a __new__ that is inherited
(#3661, #3665, #3671).

``class P(N, int)'', with a __new__ in N that calls ``super().__new__(cls, value)'',
made an int with no value, and comparing it ended the session.  A float was refused.
``class C(Mixin, complex)'' was no complex at all, and neither was a mixin before
property, functools.partial, type or zip one of those.  And a subclass that inherits a
__new__ was treated as if it had none: a list subclass refused the keywords that
__new__ takes, and a complex subclass threw away the value it made.  EXPECTED is
CPython 3.14's answers.  Run this file to compare.
"""

import functools
import weakref

r = {}


def show(label, f):
    try: v = f()
    except Exception as e: v = '%s: %s' % (type(e).__name__, e)
    r[label] = v


class N:
    def __new__(cls, *a, **k):
        o = super().__new__(cls, *a, **k)
        o.tag = len(a)
        return o


class I:
    def __init__(self, *a, **k): self.seen = len(a)


class M:
    def hello(self): return 'hello'


class E: pass


def ops(p, v):
    out = []
    for f in (lambda: p == v, lambda: v == p, lambda: repr(p), lambda: hash(p) == hash(v),
              lambda: bool(p), lambda: p + p, lambda: v + p, lambda: p * 2, lambda: {p: 1}[v],
              lambda: format(p), lambda: p < v, lambda: isinstance(p, type(v)), lambda: type(p + p).__name__):
        try: out.append(f())
        except Exception as e: out.append(type(e).__name__)
    return repr(out)


for mix in (N, I, M, E):
    for v in (5, 2.5, 1j):
        class P(mix, type(v)): pass
        class Q(P): pass
        label = '%s, %s' % (mix.__name__, type(v).__name__)
        show(label, lambda: ops(P(v), v))
        show(label + ', subclass', lambda: ops(Q(v), v))
        show(label + ', empty', lambda: ops(P(), type(v)()))
        show(label + ', attributes', lambda: (getattr(P(v), 'tag', None), getattr(Q(v), 'seen', None),
                                              type(Q(v)) is Q, hasattr(P(v), 'hello')))


class NI(N, int): pass
class NF(N, float): pass
class NC(N, complex): pass


show('int, arguments', lambda: (NI('ff', 16), NI('ff', base=16), NI(3.7), NI(3) + 1))
show('int, bad text', lambda: NI('x'))
show('int, three', lambda: NI(1, 2, 3))
show('float, arguments', lambda: (NF('2.5'), NF(1), NF('nan') != NF('nan')))
show('float, keyword', lambda: NF(x=1))
show('float, two', lambda: NF(1, 2))
show('complex, arguments', lambda: (NC(1, 2), NC(real=1, imag=2), NC('1+2j'), NC(1j).real, NC(1j).imag))
show('complex, keyword', lambda: NC(x=1))
show('complex, three', lambda: NC(1, 2, 3))
show('complex itself, three', lambda: complex(1, 2, 3))
show('called on the type', lambda: (complex.__new__(NC, 1, 2), int.__new__(NI, 4), float.__new__(NF, 4),
                                    complex.__new__(NC, imag=2), float.__new__(float, '1.5')))
show('float, not a subtype', lambda: float.__new__(int, 1))
show('float, two on the type', lambda: float.__new__(NF, 1, 2))
show('complex, not a subtype', lambda: complex.__new__(int, 1, 2))


class G(list):
    def __new__(cls, *a, **k): return super().__new__(cls)
class G2(G): pass
class S(set):
    def __new__(cls, *a, **k): return super().__new__(cls)
class S2(S): pass
class Z(frozenset):
    def __new__(cls, a=(), *r, **k): return super().__new__(cls, a)
class Z2(Z): pass
class C(complex):
    def __new__(cls, v, w=0, **k): return super().__new__(cls, 2 * v)
class C2(C): pass
class C3(C):
    def __init__(self, *a, **k): self.a = a
class L(list): pass
class LA(list): pass
def new(cls, *a, **k): return list.__new__(cls)
LA.__new__ = new
class LA2(LA): pass


show('list, keyword', lambda: (G(x=1), G2(x=1), G2([1, 2], x=1), type(G2()) is G2))
show('list, three', lambda: G(1, 2, 3))
show('list, three inherited', lambda: G2(1, 2, 3))
show('list, not iterable', lambda: G2(1))
show('list, no __new__', lambda: L(x=1))
show('list, assigned', lambda: (LA(x=1), LA2([3], x=1)))
show('set, keyword', lambda: S2(x=1))
show('set, two', lambda: S2(1, 2))
show('set, one', lambda: sorted(S2([2, 1])))
show('frozenset', lambda: (Z([1], 2, x=3) == {1}, Z2([1], 2, x=3) == {1}, len(Z2(x=1))))
show('complex', lambda: (C(1j), C2(1j), C2(1, 2, x=1), C3(1j), C3(1j, 5).a))


# Any built-in base gives the instance its layout, whatever stands before it.
class Deep1: pass
class Deep2(Deep1): pass
class Deep3(Deep2): pass
class Deep4(Deep3):
    def hello(self): return 'deep hello'


OTHERS = [
    ('partial', functools.partial, (int, '12'), lambda p: (p(), p.func is int)),
    ('ref', weakref.ref, (E,), lambda p: p() is E),
    ('enumerate', enumerate, ([7],), list),
    ('zip', zip, ([1], [2]), list),
    ('map', map, (str, [1]), list),
    ('filter', filter, (None, [0, 1]), list),
    ('property', property, (len,), lambda p: p.fget is len),
    ('staticmethod', staticmethod, (len,), lambda p: p.__func__ is len),
    ('classmethod', classmethod, (len,), lambda p: p.__func__ is len),
    ('type', type, ('X', (), {'a': 1}), lambda p: (p.__name__, p.a, type(p()) is p)),
    ('ValueError', ValueError, (1, 2), lambda p: p.args),
    ('OSError', OSError, (2, 'x'), lambda p: (p.errno, str(p))),
]
for name, base, args, read in OTHERS:
    def made(mix):
        class P(mix, base): pass
        class Q(P): pass
        p = P(*args)
        return read(p), read(Q(*args)), isinstance(p, base), P.__base__ is base, getattr(p, 'hello', str)()
    show('E, ' + name, lambda: made(E))
    show('deep, ' + name, lambda: made(Deep4))


class Loud:
    def __repr__(self): return 'loud ' + type(super().__repr__()).__name__
    def __setstate__(self, state): return 'mixin'
class LP(Loud, functools.partial): pass
class Named:
    def __set_name__(self, owner, name): self.named = name; super().__set_name__(owner, name)
class NP(Named, property): pass
class NP2(property):
    def __set_name__(self, owner, name): self.named = name; super().__set_name__(owner, name)
class Holder:
    x = NP(lambda self: 5)
    y = NP2(lambda self: 6)
class MetaMix:
    def __call__(cls, *a): return ('made', super().__call__(*a))
class Meta(MetaMix, type): pass
class Made(metaclass=Meta): pass


show('mixin method wins', lambda: (repr(LP(int, '7')), LP(int).__setstate__(1), LP(int, '7')()))
show('property in a class', lambda: (Holder().x, Holder.__dict__['x'].named, Holder().y,
                                    Holder.__dict__['y'].named, Holder.__dict__['y'].__name__))
show('metaclass', lambda: (Made()[0], type(Made()[1]) is Made, type(Made) is Meta))
show('type() call', lambda: type('T', (E, complex), {})(1j) == 1j)
show('type() call, property', lambda: type('T', (Deep4, property), {})(len).fget is len)

EXPECTED = {
    'N, int': "[True, True, '5', True, True, 10, 10, 10, 1, '5', False, True, 'int']",
    'N, int, subclass': "[True, True, '5', True, True, 10, 10, 10, 1, '5', False, True, 'int']",
    'N, int, empty': "[True, True, '0', True, False, 0, 0, 0, 1, '0', False, True, 'int']",
    'N, int, attributes': (1, None, True, False),
    'N, float': "[True, True, '2.5', True, True, 5.0, 5.0, 5.0, 1, '2.5', False, True, 'float']",
    'N, float, subclass': "[True, True, '2.5', True, True, 5.0, 5.0, 5.0, 1, '2.5', False, True, 'float']",
    'N, float, empty': "[True, True, '0.0', True, False, 0.0, 0.0, 0.0, 1, '0.0', False, True, 'float']",
    'N, float, attributes': (1, None, True, False),
    'N, complex': "[True, True, '1j', True, True, 2j, 2j, 2j, 1, '1j', 'TypeError', True, 'complex']",
    'N, complex, subclass': "[True, True, '1j', True, True, 2j, 2j, 2j, 1, '1j', 'TypeError', True, 'complex']",
    'N, complex, empty': "[True, True, '0j', True, False, 0j, 0j, 0j, 1, '0j', 'TypeError', True, 'complex']",
    'N, complex, attributes': (1, None, True, False),
    'I, int': "[True, True, '5', True, True, 10, 10, 10, 1, '5', False, True, 'int']",
    'I, int, subclass': "[True, True, '5', True, True, 10, 10, 10, 1, '5', False, True, 'int']",
    'I, int, empty': "[True, True, '0', True, False, 0, 0, 0, 1, '0', False, True, 'int']",
    'I, int, attributes': (None, 1, True, False),
    'I, float': "[True, True, '2.5', True, True, 5.0, 5.0, 5.0, 1, '2.5', False, True, 'float']",
    'I, float, subclass': "[True, True, '2.5', True, True, 5.0, 5.0, 5.0, 1, '2.5', False, True, 'float']",
    'I, float, empty': "[True, True, '0.0', True, False, 0.0, 0.0, 0.0, 1, '0.0', False, True, 'float']",
    'I, float, attributes': (None, 1, True, False),
    'I, complex': "[True, True, '1j', True, True, 2j, 2j, 2j, 1, '1j', 'TypeError', True, 'complex']",
    'I, complex, subclass': "[True, True, '1j', True, True, 2j, 2j, 2j, 1, '1j', 'TypeError', True, 'complex']",
    'I, complex, empty': "[True, True, '0j', True, False, 0j, 0j, 0j, 1, '0j', 'TypeError', True, 'complex']",
    'I, complex, attributes': (None, 1, True, False),
    'M, int': "[True, True, '5', True, True, 10, 10, 10, 1, '5', False, True, 'int']",
    'M, int, subclass': "[True, True, '5', True, True, 10, 10, 10, 1, '5', False, True, 'int']",
    'M, int, empty': "[True, True, '0', True, False, 0, 0, 0, 1, '0', False, True, 'int']",
    'M, int, attributes': (None, None, True, True),
    'M, float': "[True, True, '2.5', True, True, 5.0, 5.0, 5.0, 1, '2.5', False, True, 'float']",
    'M, float, subclass': "[True, True, '2.5', True, True, 5.0, 5.0, 5.0, 1, '2.5', False, True, 'float']",
    'M, float, empty': "[True, True, '0.0', True, False, 0.0, 0.0, 0.0, 1, '0.0', False, True, 'float']",
    'M, float, attributes': (None, None, True, True),
    'M, complex': "[True, True, '1j', True, True, 2j, 2j, 2j, 1, '1j', 'TypeError', True, 'complex']",
    'M, complex, subclass': "[True, True, '1j', True, True, 2j, 2j, 2j, 1, '1j', 'TypeError', True, 'complex']",
    'M, complex, empty': "[True, True, '0j', True, False, 0j, 0j, 0j, 1, '0j', 'TypeError', True, 'complex']",
    'M, complex, attributes': (None, None, True, True),
    'E, int': "[True, True, '5', True, True, 10, 10, 10, 1, '5', False, True, 'int']",
    'E, int, subclass': "[True, True, '5', True, True, 10, 10, 10, 1, '5', False, True, 'int']",
    'E, int, empty': "[True, True, '0', True, False, 0, 0, 0, 1, '0', False, True, 'int']",
    'E, int, attributes': (None, None, True, False),
    'E, float': "[True, True, '2.5', True, True, 5.0, 5.0, 5.0, 1, '2.5', False, True, 'float']",
    'E, float, subclass': "[True, True, '2.5', True, True, 5.0, 5.0, 5.0, 1, '2.5', False, True, 'float']",
    'E, float, empty': "[True, True, '0.0', True, False, 0.0, 0.0, 0.0, 1, '0.0', False, True, 'float']",
    'E, float, attributes': (None, None, True, False),
    'E, complex': "[True, True, '1j', True, True, 2j, 2j, 2j, 1, '1j', 'TypeError', True, 'complex']",
    'E, complex, subclass': "[True, True, '1j', True, True, 2j, 2j, 2j, 1, '1j', 'TypeError', True, 'complex']",
    'E, complex, empty': "[True, True, '0j', True, False, 0j, 0j, 0j, 1, '0j', 'TypeError', True, 'complex']",
    'E, complex, attributes': (None, None, True, False),
    'int, arguments': (255, 255, 3, 4),
    'int, bad text': "ValueError: invalid literal for int() with base 10: 'x'",
    'int, three': 'TypeError: int() takes at most 2 arguments (3 given)',
    'float, arguments': (2.5, 1.0, True),
    'float, keyword': 'TypeError: float() takes no keyword arguments',
    'float, two': 'TypeError: float expected at most 1 argument, got 2',
    'complex, arguments': ((1+2j), (1+2j), (1+2j), 0.0, 1.0),
    'complex, keyword': "TypeError: complex() got an unexpected keyword argument 'x'",
    'complex, three': 'TypeError: complex() takes at most 2 arguments (3 given)',
    'complex itself, three': 'TypeError: complex() takes at most 2 arguments (3 given)',
    'called on the type': ((1+2j), 4, 4.0, 2j, 1.5),
    'float, not a subtype': 'TypeError: float.__new__(int): int is not a subtype of float',
    'float, two on the type': 'TypeError: float expected at most 1 argument, got 2',
    'complex, not a subtype': 'TypeError: complex.__new__(int): int is not a subtype of complex',
    'list, keyword': ([], [], [1, 2], True),
    'list, three': 'TypeError: list expected at most 1 argument, got 3',
    'list, three inherited': 'TypeError: list expected at most 1 argument, got 3',
    'list, not iterable': "TypeError: 'int' object is not iterable",
    'list, no __new__': 'TypeError: list() takes no keyword arguments',
    'list, assigned': ([], [3]),
    'set, keyword': 'TypeError: set() takes no keyword arguments',
    'set, two': 'TypeError: S2 expected at most 1 argument, got 2',
    'set, one': [1, 2],
    'frozenset': (True, True, 0),
    'complex': (2j, 2j, (2+0j), 2j, (1j, 5)),
    'E, partial': ((12, True), (12, True), True, True, ''),
    'deep, partial': ((12, True), (12, True), True, True, 'deep hello'),
    'E, ref': (True, True, True, True, ''),
    'deep, ref': (True, True, True, True, 'deep hello'),
    'E, enumerate': ([(0, 7)], [(0, 7)], True, True, ''),
    'deep, enumerate': ([(0, 7)], [(0, 7)], True, True, 'deep hello'),
    'E, zip': ([(1, 2)], [(1, 2)], True, True, ''),
    'deep, zip': ([(1, 2)], [(1, 2)], True, True, 'deep hello'),
    'E, map': (['1'], ['1'], True, True, ''),
    'deep, map': (['1'], ['1'], True, True, 'deep hello'),
    'E, filter': ([1], [1], True, True, ''),
    'deep, filter': ([1], [1], True, True, 'deep hello'),
    'E, property': (True, True, True, True, ''),
    'deep, property': (True, True, True, True, 'deep hello'),
    'E, staticmethod': (True, True, True, True, ''),
    'deep, staticmethod': (True, True, True, True, 'deep hello'),
    'E, classmethod': (True, True, True, True, ''),
    'deep, classmethod': (True, True, True, True, 'deep hello'),
    'E, type': (('X', 1, True), ('X', 1, True), True, True, ''),
    'deep, type': (('X', 1, True), ('X', 1, True), True, True, 'deep hello'),
    'E, ValueError': ((1, 2), (1, 2), True, True, ''),
    'deep, ValueError': ((1, 2), (1, 2), True, True, 'deep hello'),
    'E, OSError': ((2, '[Errno 2] x'), (2, '[Errno 2] x'), True, True, ''),
    'deep, OSError': ((2, '[Errno 2] x'), (2, '[Errno 2] x'), True, True, 'deep hello'),
    'mixin method wins': ('loud str', 'mixin', 7),
    'property in a class': (5, 'x', 6, 'y', 'y'),
    'metaclass': ('made', True, True),
    'type() call': True,
    'type() call, property': True,
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
