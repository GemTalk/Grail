"""A class statement in exec'd code, as CPython runs it.

Plan P5.4 builds a class an exec'd (or eval'd, or compile()'d) source defines
through IR: the class body in a helper the doit performs, and each method
built while the doit is, with the doit's own names as the method's literals,
installed once the class exists.  Until then every such class was compiled
from Smalltalk text at run time, one compile per method, against the doit's
scope.  These checks cover what that change has to keep: a method reading a
global the doit binds AFTER the class statement, zero-argument super() and
__class__, a class in an exec inside a function, a class in an ``if'' or
``for'' of the doit and in a def of it, class decorators, a metaclass with
keywords, __init_subclass__, __set_name__, a dataclass and an enum defined in
exec'd code, a method's frame globals (#3505), a copy of an exec'd method onto a
class with two bases, and a class under a ``__builtins__'' override.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

RESULTS = {}


def run(src, g=None):
    g = {} if g is None else g
    try:
        exec(src, g)
        return g.get('r')
    except Exception as e:
        return 'raised ' + type(e).__name__ + ': ' + str(e)


def run2(src):
    g = {'c': 'gc', 'd': 'gd'}
    l = {'b': 'lb', 'd': 'ld'}
    try:
        exec(src, g, l)
        return l.get('r')
    except Exception as e:
        return 'raised ' + type(e).__name__ + ': ' + str(e)


def in_a_function():
    g = {'z': 5}
    exec('''
class E:
    y = z
    def m(self):
        return z + self.y
r = E().m()
''', g)
    return g['r']


RESULTS['a method reads a global bound after the class'] = run('''
class C:
    def get(self):
        return later * 2
later = 21
r = C().get()
''')

RESULTS['a method reads the global as it is when called'] = run('''
x = 1
class R:
    def get(self):
        return x
o = R()
a = o.get()
x = 2
r = (a, o.get())
''')

RESULTS['an unbound global raises NameError'] = run('''
class U:
    def get(self):
        return nowhere
try:
    U().get()
    r = 'no error'
except NameError as e:
    r = str(e)
''')

RESULTS['zero-argument super'] = run('''
class A:
    def f(self):
        return 'A'
    @classmethod
    def make(cls):
        return 'A:' + cls.__name__
class B(A):
    def f(self):
        return 'B' + super().f()
    @classmethod
    def make(cls):
        return 'B>' + super().make()
r = (B().f(), B.make())
''')

RESULTS['__class__ is the defining class'] = run('''
class K:
    def who(self):
        return __class__
class L(K):
    pass
r = (L().who() is K, L().who().__name__)
''')

RESULTS['a class in an exec inside a function'] = in_a_function()

RESULTS['a class in an if and a for of the doit'] = run('''
if True:
    class I:
        def f(self):
            return 'i'
for k in range(1):
    class J(I):
        def f(self):
            return super().f() + 'j'
r = J().f()
''')

RESULTS['a class in a def of the doit'] = run('''
base = 7
def make(n):
    class Loc:
        k = n
        def get(self):
            return self.k + base + n
        def name(self):
            return __class__.__qualname__
    return Loc
L = make(3)
base = 8
r = (L().get(), L().name())
''')

RESULTS['a class in a def of the doit calls super'] = run('''
class A:
    def f(self):
        return 'A'
def make():
    class B(A):
        def f(self):
            return 'B' + super().f()
    return B
r = make()().f()
''')

RESULTS['the class body reads the global the class rebinds'] = run('''
C = 1
class C:
    x = C
r = C.x
''')

RESULTS['the class body reads doit globals'] = run('''
v = 10
class CB:
    a = v + 1
    b = [v for _ in range(2)]
    def m(self, d=v):
        return d
r = (CB.a, CB.b, CB().m())
''')

RESULTS['the class body reads its own names first'] = run('''
b = 'g'
class K:
    b = 1
    x = b + 1
    def f(self):
        return 'f'
    g = f
    class N:
        pass
    n = N.__name__
    def m(self):
        return b
r = (K.x, K().g(), K.n, K().m())
''')

RESULTS['a class body in an exec with separate locals reads the globals'] = run2('''
class K:
    b = 1
    x = b
    y = d
    z = c
    def m(self):
        return d
r = (K.x, K.y, K.z, K().m())
''')

RESULTS['a lambda in the class body reads the class'] = run('''
class LB:
    f = lambda self: LB
r = LB().f() is LB
''')

RESULTS['a nested class'] = run('''
class Outer:
    class Inner:
        def v(self):
            return 'in'
    def w(self):
        return self.Inner().v()
r = (Outer().w(), Outer.Inner.__qualname__)
''')

RESULTS['a class decorator'] = run('''
def deco(c):
    c.tag = 'd:' + c.__name__
    return c
@deco
class D:
    pass
r = D.tag
''')

RESULTS['a metaclass with keywords'] = run('''
class M(type):
    def __new__(m, n, b, ns, **kw):
        ns['made'] = kw.get('flag')
        return super().__new__(m, n, b, ns)
class X(metaclass=M, flag=7):
    pass
r = (X.made, type(X).__name__)
''')

RESULTS['__init_subclass__'] = run('''
class Base:
    subs = []
    def __init_subclass__(cls, **kw):
        super().__init_subclass__()
        Base.subs.append((cls.__name__, kw))
class S1(Base, k=1):
    pass
class S2(Base):
    pass
r = Base.subs
''')

RESULTS['__set_name__'] = run('''
class Desc:
    def __set_name__(self, owner, name):
        self.n = (owner.__name__, name)
class O:
    d = Desc()
r = O.d.n
''')

RESULTS['a dataclass'] = run('''
from dataclasses import dataclass, field
@dataclass(order=True)
class P:
    x: int
    y: int = 3
    z: list = field(default_factory=list)
    def total(self):
        return self.x + self.y
r = (repr(P(1)), P(1) < P(2), P(1, 2) == P(1, 2), P(4).total())
''')

RESULTS['an enum'] = run('''
import enum
class Color(enum.Enum):
    RED = 1
    GREEN = 2
    def lower(self):
        return self.name.lower()
r = (repr(Color.RED), Color(2).lower(), [c.name for c in Color])
''')

RESULTS['properties, static and class methods'] = run('''
class SP:
    def __init__(self):
        self._v = 4
    @property
    def v(self):
        return self._v
    @v.setter
    def v(self, x):
        self._v = x * 10
    @staticmethod
    def s(a):
        return a * 2
    @classmethod
    def c(cls):
        return cls.__name__
o = SP()
o.v = 2
r = (o.v, SP.s(3), SP.c())
''')

RESULTS['a closure in a method reads a doit global'] = run('''
class CM:
    def f(self, n):
        def g():
            return n + base
        return g()
base = 100
r = CM().f(1)
''')

RESULTS['a method frame globals are the exec globals'] = run('''
import sys
marker = 'here'
class FG:
    def f(self):
        return sys._getframe().f_globals['marker']
r = FG().f()
''')

RESULTS['a method __globals__ is the exec dict'] = run('''
class FN:
    def f(self):
        pass
r = FN.f.__globals__['tag']
''', {'tag': 'the dict'})

RESULTS['a method copied onto a class with two bases'] = run('''
import json
class Left:
    def dumped(self):
        return json.dumps([1])
class Right:
    def other(self):
        return json.dumps([2])
class Both(Right, Left):
    pass
r = (Both().dumped(), Both().other())
''')

RESULTS['keyword arguments and defaults'] = run('''
scale = 3
class KW:
    def f(self, a, b=2, *args, c=4, **kw):
        return (a * scale, b, args, c, sorted(kw))
r = KW().f(1, c=5, d=6)
''')

RESULTS['a method qualname and name'] = run('''
class Q:
    def m(self):
        pass
r = (Q.__qualname__, Q.m.__qualname__, Q.m.__name__)
''')

RESULTS['a class redefined by a second exec'] = run('''
def make(n):
    src = "class W:\\n    def v(self):\\n        return n * 2\\n"
    g = {'n': n}
    exec(src, g)
    return g['W']
r = (make(1)().v(), make(5)().v())
''')

RESULTS['a method calls a bare eval'] = run('''
G = 10
class BE:
    def m(self):
        local = 3
        return eval('local + G')
r = BE().m()
''')

RESULTS['__class__ in a class body reads the globals'] = run2('''
class DC:
    try:
        __class__
        seen = 'no error'
    except NameError as e:
        seen = type(e).__name__
r = DC.seen
''')

RESULTS['a type alias in a class in a def reads a later global'] = run('''
def outer():
    class TA:
        global late
        type Alias = late
    return TA
late = 'late'
r = outer().Alias.__value__
''')


RESULTS['a class body reads a name its metaclass __prepare__ put there'] = run('''
class M(type):
    @classmethod
    def __prepare__(cls, *args, **kwds):
        d = super().__prepare__(*args, **kwds)
        d["hello"] = 42
        return d
class C(metaclass=M):
    seen = hello
r = (C.seen, C.hello)
''')

RESULTS['a global store in a class in a def reaches the exec globals'] = run('''
def outer():
    class GS:
        global y
        y = 'from class'
        z = y
    return GS
r = (outer().z, y)
''')

RESULTS['a global store past an enclosing local, read by a type alias'] = run('''
x = 'global'
def outer():
    x = 'nonlocal'
    class GA:
        global x
        type Alias = x
        x = 'global from class'
    return GA
r = (outer().Alias.__value__, x)
''')

RESULTS['a class in a method of a class'] = run('''
class Outer:
    def m(self):
        class Inner:
            def f(self):
                return 7
        return Inner().f()
r = Outer().m()
''')

RESULTS['a comprehension in a class body sees its frame locals'] = run('''
import sys
class FL:
    val = [sys._getframe().f_locals['a'] for a in [0]][0]
    gone = 'a' in [sys._getframe().f_locals for a in [0]][0]
r = (FL.val, FL.gone)
''')


RESULTS['a method reads the local of its def that shadows a global'] = run('''
x = 1
def outer():
    x = 'local'
    class C:
        seen = x
        def m(self):
            return x
    return C
C = outer()
r = (C.seen, C().m(), x)
''')



# Under a __builtins__ override: the class statement asks the override for
# __build_class__ after the decorators and before the bases, as
# LOAD_BUILD_CLASS does, and the class body and its methods read the
# override's builtins.
def under_builtins():
    import builtins
    seen = []

    def deco(c):
        seen.append('deco')
        return c

    def bases():
        seen.append('bases')
        return object

    missing = run('@deco\nclass A(bases()): pass\nr = 1',
                  {'__builtins__': {}, 'deco': deco, 'bases': bases})
    b = {'__build_class__': builtins.__build_class__, 'len': lambda s: 'mylen'}
    shadowed = run('''
class A:
    x = len('ab')
    class N:
        y = len('a')
    def m(self):
        return len('abc')
r = (A.x, A.N.y, A().m())
''', {'__builtins__': b, '__name__': 'm'})
    return missing, seen, shadowed


RESULTS['a class under a __builtins__ override'] = under_builtins()

EXPECTED = {
    'a method reads a global bound after the class': 42,
    'a method reads the global as it is when called': (1, 2),
    'an unbound global raises NameError': "name 'nowhere' is not defined",
    'zero-argument super': ('BA', 'B>A:B'),
    '__class__ is the defining class': (True, 'K'),
    'a class in an exec inside a function': 10,
    'a class in an if and a for of the doit': 'ij',
    'a class in a def of the doit': (14, 'make.<locals>.Loc'),
    'a class in a def of the doit calls super': 'BA',
    'the class body reads the global the class rebinds': 1,
    'the class body reads doit globals': (11, [10, 10], 10),
    'the class body reads its own names first': (2, 'f', 'N', 'g'),
    'a class body in an exec with separate locals reads the globals': (1, 'gd', 'gc', 'gd'),
    'a lambda in the class body reads the class': True,
    'a nested class': ('in', 'Outer.Inner'),
    'a class decorator': 'd:D',
    'a metaclass with keywords': (7, 'M'),
    '__init_subclass__': [('S1', {'k': 1}), ('S2', {})],
    '__set_name__': ('O', 'd'),
    'a dataclass': ('P(x=1, y=3, z=[])', True, True, 7),
    'an enum': ('<Color.RED: 1>', 'green', ['RED', 'GREEN']),
    'properties, static and class methods': (20, 6, 'SP'),
    'a closure in a method reads a doit global': 101,
    'a method frame globals are the exec globals': 'here',
    'a method __globals__ is the exec dict': 'the dict',
    'a method copied onto a class with two bases': ('[1]', '[2]'),
    'keyword arguments and defaults': (3, 2, (), 5, ['d']),
    'a method qualname and name': ('Q', 'Q.m', 'm'),
    'a class redefined by a second exec': (2, 10),
    'a method calls a bare eval': 13,
    '__class__ in a class body reads the globals': 'NameError',
    'a type alias in a class in a def reads a later global': 'late',
    'a class body reads a name its metaclass __prepare__ put there': (42, 42),
    'a global store in a class in a def reaches the exec globals': ('from class', 'from class'),
    'a global store past an enclosing local, read by a type alias': ('global from class', 'global from class'),
    'a class in a method of a class': 7,
    'a comprehension in a class body sees its frame locals': (0, False),
    'a method reads the local of its def that shadows a global': ('local', 'local', 1),
    'a class under a __builtins__ override': ('raised NameError: __build_class__ not found', [], ('mylen', 'mylen', 'mylen')),
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
