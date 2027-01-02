"""What a call says when its arguments do not fit, and ``in`` on the wrong types.

A method's receiver is a parameter like any other: ``o.m(1, self=2)`` gives it
two values, which Grail accepted and dropped (#1370), and ``C.m(self=o)`` is a
call with one value for it, which Grail refused (#2608).  ``C.n(1, 2)`` named a
descriptor instead of the count (#2650), and ``x in s`` named GemStone's class
of x (#2785) or used the words of Python 3.13 (#2786).
"""

import functools
import sys

r = {}


def t(k, fn):
    try:
        v = fn()
    except Exception as e:
        v = '%s: %s' % (type(e).__name__, str(e).replace(__name__ + '.', 'mod.'))
    r[k] = v if type(v) in (str, int, tuple, list) else type(v).__name__

def f(a, b=None): return (a, b)
def two(a, b): return (a, b)
def kw(a, **k): return (a, k)
def star(a, *args): return (a, args)
def ko(a, *, c=1): return (a, c)
def po(a, /, b=2): return (a, b)
def pokw(a, /, **k): return (a, k)
def none(): return 1
class C:
    def m(self, a, b=None): return (a, b)
    def n(self): return 'n'
    @classmethod
    def c(cls, a, b=1): return (a, b)
    @staticmethod
    def s(a, b=1): return (a, b)
    def __init__(self, x=0, y=0): self.x = x
    def __call__(self, a, b=1): return (a, b)
o = C()
lam = lambda a, b=None: (a, b)
A2 = {'a': 2}
t('f pos+kw', lambda: f(1, a=2)); t('f b', lambda: f(1, 2, b=3)); t('f **', lambda: f(1, **A2))
t('two', lambda: two(1, 2, a=3)); t('two kw', lambda: two(1, a=3)); t('two ok', lambda: two(b=1, a=3))
t('kw', lambda: kw(1, a=2)); t('kw **', lambda: kw(1, **A2)); t('kw ok', lambda: kw(1, b=2))
t('star', lambda: star(1, 2, a=3)); t('star *', lambda: star(*[1, 2], a=3))
t('ko', lambda: ko(1, a=2)); t('ko c', lambda: ko(1, c=2)); t('ko unexpected', lambda: ko(1, d=2))
t('po', lambda: po(1, a=2)); t('po b', lambda: po(1, 2, b=3)); t('pokw', lambda: pokw(1, a=2))
t('none', lambda: none(a=1))
t('m', lambda: o.m(1, a=2)); t('m self', lambda: o.m(1, self=2)); t('m b', lambda: o.m(1, 2, b=2)); t('C.m', lambda: C.m(o, 1, a=3))
t('C.n self', lambda: C.n(self=o)); t('C.m self', lambda: C.m(self=o, a=1)); t('C.m self 2', lambda: C.m(o, 1, self=o))
t('c', lambda: o.c(1, a=2)); t('C.c', lambda: C.c(1, a=2)); t('s', lambda: C.s(1, a=2)); t('o.s', lambda: o.s(1, a=2))
t('init', lambda: C(1, x=2)); t('call', lambda: o(1, a=2))
t('lam', lambda: lam(1, a=2)); t('lam **', lambda: lam(1, **A2))
def outer():
    def nf(a, b=None): return (a, b)
    def nk(a, **k): return (a, k)
    t('nested', lambda: nf(1, a=2)); t('nested **', lambda: nf(1, **A2)); t('nested kw', lambda: nk(1, a=2))
    def gen(a, b=1): yield a
    t('gen', lambda: list(gen(1, a=2)))
outer()
def gen(a, b=1): yield a
t('mgen', lambda: list(gen(1, a=2)))
fv = f
t('var', lambda: fv(1, a=2)); t('getattr', lambda: getattr(o, 'm')(1, a=2))
t('partial', lambda: functools.partial(f, 1)(a=2))
t('dup kw', lambda: f(**A2, **A2)); t('dup kw 2', lambda: f(a=1, **A2)); t('nonstr', lambda: f(**{1: 2}))
t('n(1,2)', lambda: C.n(1, 2)); t('o.n(1)', lambda: o.n(1)); t('C.n()', lambda: C.n()); t('C.n(5)', lambda: C.n(5))
t('in None', lambda: 0 in None); t('in 5', lambda: 0 in 5); t('not in', lambda: 0 not in None)
t('int in str', lambda: 0 in ''); t('float in str', lambda: 1.5 in ''); t('list in str', lambda: [1] in 'a'); t('o in str', lambda: o in 'a'); t('None in str', lambda: None in '')
t('bytes in str', lambda: b'a' in 'a'); t('str in bytes', lambda: 'a' in b'a'); t('300 in bytes', lambda: 300 in b'a'); t('float in bytes', lambda: 1.5 in b'a')

t('star lam', lambda: lam(*3)); t('star f', lambda: f(*3)); t('dstar lam', lambda: lam(**3))

class C:
    def m(self, a, b=None): return (a, b)
    def n(self): return 'n'
    def fix(self, a): return a
    def kw(self, **k): return sorted(k)
    def akw(self, a, **k): return (a, sorted(k))
    def va(self, *a): return a
    def vkw(*a, **k): return (len(a), sorted(k))
    def po(self, /, **k): return sorted(k)
    def po2(self, /, a): return a
    def ko(self, *, x=1): return x
    def __init__(self, **k): self.k = k
    @classmethod
    def c(cls, a): return a
    @classmethod
    def ck(cls, **k): return sorted(k)
    @staticmethod
    def s(self, a=1): return (self, a)
    def gen(self, a): yield a
    async def co(self, a): return a
    def __call__(self, a=0, **k): return (a, sorted(k))
o = C()
for name in ('m', 'n', 'fix', 'kw', 'akw', 'va', 'vkw', 'po', 'po2', 'ko', 'gen'):
    t('2 o.%s(self=1)' % name, lambda: getattr(o, name)(self=1))
    t('2 o.%s(1, self=1)' % name, lambda: getattr(o, name)(1, self=1))
    t('2 C.%s(self=o)' % name, lambda: getattr(C, name)(self=o) if name != 'gen' else 'x')
    t('2 C.%s(self=o, a=2)' % name, lambda: getattr(C, name)(self=o, a=2) if name != 'gen' else 'x')
    t('2 C.%s(a=2)' % name, lambda: getattr(C, name)(a=2))
    t('2 C.%s(o, self=2)' % name, lambda: getattr(C, name)(o, self=2))
    t('2 C.%s()' % name, lambda: getattr(C, name)() if name != 'vkw' else 0)
t('2 direct n', lambda: o.n(self=1)); t('2 direct fix', lambda: o.fix(1, self=1)); t('2 direct fix2', lambda: o.fix(a=1, self=1))
t('2 direct kw', lambda: o.kw(self=1)); t('2 direct C.fix', lambda: C.fix(self=o, a=5)); t('2 direct C.fix2', lambda: C.fix(a=5, self=o))
t('2 init', lambda: C(self=1)); t('2 call', lambda: o(self=1))
t('2 c', lambda: C.c(cls=1, a=1)); t('2 c2', lambda: C.c(1, cls=1)); t('2 ck', lambda: C.ck(cls=1)); t('2 o.ck', lambda: o.ck(cls=1))
t('2 s', lambda: C.s(self=3)); t('2 s2', lambda: o.s(3, self=3)); t('2 list', lambda: list(C.gen(self=o, a=4)))
t('2 foreign', lambda: C.fix(self='str', a=1)); t('2 foreign int', lambda: C.fix(self=5, a=1)); t('2 foreign n', lambda: C.n(self=None))
class D(C):
    def fix(self, a): return ('D', super().fix(a))
    def kw(self, **k): return ('D', super().kw(**k))
t('2 D', lambda: C.fix(self=D(), a=1)); t('2 D2', lambda: D.fix(self=D(), a=1)); t('2 D kw', lambda: D().kw(self=2))
t('2 D inherited', lambda: D.m(self=D(), a=1))

# A misspelled keyword, with the parameter it is nearest to (#3149).


def sp(apple, b=1, *, value=2, VALUE=3): return 1
def sp2(x, /, xy=1, naïve=2): return 1
def sp3(ab, abc, abcd): return 1
class S:
    def m(self, value): return 1
    @classmethod
    def c(cls, value): return 1
    @classmethod
    def cd(cls, value=1): return 1
    @staticmethod
    def s(value): return 1
    def none(self): return 1
    def __init__(self, width=1): pass
s = S()
for word in ('appel', 'Apple', 'aple', 'apples', 'pineapple', 'valu', 'Value', 'vALUE', 'c', 'bb', 'valuexx', 'x' * 50, 'appl\u00e9'):
    t('near ' + word, lambda: sp(1, **{word: 2}))
for word in ('x', 'xyz', 'yx', 'na\u00efv', 'naive', 'xx'):
    t('near2 ' + word, lambda: sp2(1, **{word: 2}))
for word in ('a', 'abcde', 'acb', 'abdc', 'bcd'):
    t('near3 ' + word, lambda: sp3(1, 2, 3, **{word: 2}))
t('near m', lambda: s.m(valeu=1)); t('near C.m', lambda: S.m(s, valeu=1)); t('near C.m self', lambda: S.m(slef=s, value=1))
t('near c', lambda: S.c(valeu=1)); t('near cd', lambda: S.cd(valeu=1)); t('near s', lambda: S.s(valeu=1))
t('near o.c', lambda: s.c(valeu=1)); t('near none', lambda: s.none(slef=1)); t('near init', lambda: S(widht=1))
t('near getattr', lambda: getattr(s, 'm')(valeu=1)); t('near direct', lambda: sp(1, appel=2))
t('near lambda', lambda: (lambda value: 1)(valeu=1))


def sp4():
    def inner(value): return 1
    t('near nested', lambda: inner(valeu=1))


sp4()
t('surrogate', lambda: 0 in '\ud800'); t('module', lambda: 0 in sys); t('function', lambda: 0 in t); t('class', lambda: 0 in S)
t('instance', lambda: 0 in s)


# x in something that cannot be iterated (#2786).
import enum
class M(type):
    def __contains__(c, x): return x == 1
class A(metaclass=M): pass
class MI(type):
    def __iter__(c): return iter([1, 2])
class B(metaclass=MI): pass
class E(enum.Enum): X = 1
class S: pass
class G:
    def __class_getitem__(c, i): return i
class I1:
    def __iter__(s): raise TypeError('mine')
class I2:
    def __iter__(s): return 5
class I3:
    def __iter__(s): raise ValueError('mine')
class I4:
    def __iter__(s):
        raise TypeError('late')
        yield
class I5:
    __iter__ = None
class I6:
    def __iter__(s): return None

for c in (A, B, E, S, G, int, list, dict, type, M, object):
    t('in class ' + c.__name__, lambda: 1 in c)
for c in (I1, I2, I3, I4, I5, I6):
    t('in ' + c.__name__, lambda: 1 in c())
t('not in class', lambda: 1 not in S); t('list class', lambda: list(S))

EXPECTED = {
    'f pos+kw': "TypeError: f() got multiple values for argument 'a'",
    'f b': "TypeError: f() got multiple values for argument 'b'",
    'f **': "TypeError: f() got multiple values for argument 'a'",
    'two': "TypeError: two() got multiple values for argument 'a'",
    'two kw': "TypeError: two() got multiple values for argument 'a'",
    'two ok': (3, 1),
    'kw': "TypeError: kw() got multiple values for argument 'a'",
    'kw **': "TypeError: kw() got multiple values for argument 'a'",
    'kw ok': (1, {'b': 2}),
    'star': "TypeError: star() got multiple values for argument 'a'",
    'star *': "TypeError: star() got multiple values for argument 'a'",
    'ko': "TypeError: ko() got multiple values for argument 'a'",
    'ko c': (1, 2),
    'ko unexpected': "TypeError: ko() got an unexpected keyword argument 'd'",
    'po': "TypeError: po() got some positional-only arguments passed as keyword arguments: 'a'",
    'po b': "TypeError: po() got multiple values for argument 'b'",
    'pokw': (1, {'a': 2}),
    'none': "TypeError: none() got an unexpected keyword argument 'a'",
    'm': "TypeError: C.m() got multiple values for argument 'a'",
    'm self': "TypeError: C.m() got multiple values for argument 'self'",
    'm b': "TypeError: C.m() got multiple values for argument 'b'",
    'C.m': "TypeError: C.m() got multiple values for argument 'a'",
    'C.n self': 'n',
    'C.m self': (1, None),
    'C.m self 2': "TypeError: C.m() got multiple values for argument 'self'",
    'c': "TypeError: C.c() got multiple values for argument 'a'",
    'C.c': "TypeError: C.c() got multiple values for argument 'a'",
    's': "TypeError: C.s() got multiple values for argument 'a'",
    'o.s': "TypeError: C.s() got multiple values for argument 'a'",
    'init': "TypeError: C.__init__() got multiple values for argument 'x'",
    'call': "TypeError: C.__call__() got multiple values for argument 'a'",
    'lam': "TypeError: <lambda>() got multiple values for argument 'a'",
    'lam **': "TypeError: <lambda>() got multiple values for argument 'a'",
    'nested': "TypeError: outer.<locals>.nf() got multiple values for argument 'a'",
    'nested **': "TypeError: outer.<locals>.nf() got multiple values for argument 'a'",
    'nested kw': "TypeError: outer.<locals>.nk() got multiple values for argument 'a'",
    'gen': "TypeError: outer.<locals>.gen() got multiple values for argument 'a'",
    'mgen': "TypeError: gen() got multiple values for argument 'a'",
    'var': "TypeError: f() got multiple values for argument 'a'",
    'getattr': "TypeError: C.m() got multiple values for argument 'a'",
    'partial': "TypeError: f() got multiple values for argument 'a'",
    'dup kw': "TypeError: mod.f() got multiple values for keyword argument 'a'",
    'dup kw 2': "TypeError: mod.f() got multiple values for keyword argument 'a'",
    'nonstr': 'TypeError: keywords must be strings',
    'n(1,2)': 'TypeError: C.n() takes 1 positional argument but 2 were given',
    'o.n(1)': 'TypeError: C.n() takes 1 positional argument but 2 were given',
    'C.n()': "TypeError: C.n() missing 1 required positional argument: 'self'",
    'C.n(5)': 'n',
    'in None': "TypeError: argument of type 'NoneType' is not a container or iterable",
    'in 5': "TypeError: argument of type 'int' is not a container or iterable",
    'not in': "TypeError: argument of type 'NoneType' is not a container or iterable",
    'int in str': "TypeError: 'in <string>' requires string as left operand, not int",
    'float in str': "TypeError: 'in <string>' requires string as left operand, not float",
    'list in str': "TypeError: 'in <string>' requires string as left operand, not list",
    'o in str': "TypeError: 'in <string>' requires string as left operand, not C",
    'None in str': "TypeError: 'in <string>' requires string as left operand, not NoneType",
    'bytes in str': "TypeError: 'in <string>' requires string as left operand, not bytes",
    'str in bytes': "TypeError: a bytes-like object is required, not 'str'",
    '300 in bytes': 'ValueError: byte must be in range(0, 256)',
    'float in bytes': "TypeError: a bytes-like object is required, not 'float'",
    'star lam': 'TypeError: mod.<lambda>() argument after * must be an iterable, not int',
    'star f': 'TypeError: mod.f() argument after * must be an iterable, not int',
    'dstar lam': 'TypeError: mod.<lambda>() argument after ** must be a mapping, not int',
    '2 o.m(self=1)': "TypeError: C.m() got multiple values for argument 'self'",
    '2 o.m(1, self=1)': "TypeError: C.m() got multiple values for argument 'self'",
    '2 C.m(self=o)': "TypeError: C.m() missing 1 required positional argument: 'a'",
    '2 C.m(self=o, a=2)': (2, None),
    '2 C.m(a=2)': "TypeError: C.m() missing 1 required positional argument: 'self'",
    '2 C.m(o, self=2)': "TypeError: C.m() got multiple values for argument 'self'",
    '2 C.m()': "TypeError: C.m() missing 2 required positional arguments: 'self' and 'a'",
    '2 o.n(self=1)': "TypeError: C.n() got multiple values for argument 'self'",
    '2 o.n(1, self=1)': "TypeError: C.n() got multiple values for argument 'self'",
    '2 C.n(self=o)': 'n',
    '2 C.n(self=o, a=2)': "TypeError: C.n() got an unexpected keyword argument 'a'",
    '2 C.n(a=2)': "TypeError: C.n() got an unexpected keyword argument 'a'",
    '2 C.n(o, self=2)': "TypeError: C.n() got multiple values for argument 'self'",
    '2 C.n()': "TypeError: C.n() missing 1 required positional argument: 'self'",
    '2 o.fix(self=1)': "TypeError: C.fix() got multiple values for argument 'self'",
    '2 o.fix(1, self=1)': "TypeError: C.fix() got multiple values for argument 'self'",
    '2 C.fix(self=o)': "TypeError: C.fix() missing 1 required positional argument: 'a'",
    '2 C.fix(self=o, a=2)': 2,
    '2 C.fix(a=2)': "TypeError: C.fix() missing 1 required positional argument: 'self'",
    '2 C.fix(o, self=2)': "TypeError: C.fix() got multiple values for argument 'self'",
    '2 C.fix()': "TypeError: C.fix() missing 2 required positional arguments: 'self' and 'a'",
    '2 o.kw(self=1)': "TypeError: C.kw() got multiple values for argument 'self'",
    '2 o.kw(1, self=1)': "TypeError: C.kw() got multiple values for argument 'self'",
    '2 C.kw(self=o)': [],
    '2 C.kw(self=o, a=2)': ['a'],
    '2 C.kw(a=2)': "TypeError: C.kw() missing 1 required positional argument: 'self'",
    '2 C.kw(o, self=2)': "TypeError: C.kw() got multiple values for argument 'self'",
    '2 C.kw()': "TypeError: C.kw() missing 1 required positional argument: 'self'",
    '2 o.akw(self=1)': "TypeError: C.akw() got multiple values for argument 'self'",
    '2 o.akw(1, self=1)': "TypeError: C.akw() got multiple values for argument 'self'",
    '2 C.akw(self=o)': "TypeError: C.akw() missing 1 required positional argument: 'a'",
    '2 C.akw(self=o, a=2)': (2, []),
    '2 C.akw(a=2)': "TypeError: C.akw() missing 1 required positional argument: 'self'",
    '2 C.akw(o, self=2)': "TypeError: C.akw() got multiple values for argument 'self'",
    '2 C.akw()': "TypeError: C.akw() missing 2 required positional arguments: 'self' and 'a'",
    '2 o.va(self=1)': "TypeError: C.va() got multiple values for argument 'self'",
    '2 o.va(1, self=1)': "TypeError: C.va() got multiple values for argument 'self'",
    '2 C.va(self=o)': (),
    '2 C.va(self=o, a=2)': "TypeError: C.va() got an unexpected keyword argument 'a'",
    '2 C.va(a=2)': "TypeError: C.va() got an unexpected keyword argument 'a'",
    '2 C.va(o, self=2)': "TypeError: C.va() got multiple values for argument 'self'",
    '2 C.va()': "TypeError: C.va() missing 1 required positional argument: 'self'",
    '2 o.vkw(self=1)': (1, ['self']),
    '2 o.vkw(1, self=1)': (2, ['self']),
    '2 C.vkw(self=o)': (0, ['self']),
    '2 C.vkw(self=o, a=2)': (0, ['a', 'self']),
    '2 C.vkw(a=2)': (0, ['a']),
    '2 C.vkw(o, self=2)': (1, ['self']),
    '2 C.vkw()': 0,
    '2 o.po(self=1)': ['self'],
    '2 o.po(1, self=1)': 'TypeError: C.po() takes 1 positional argument but 2 were given',
    '2 C.po(self=o)': "TypeError: C.po() missing 1 required positional argument: 'self'",
    '2 C.po(self=o, a=2)': "TypeError: C.po() missing 1 required positional argument: 'self'",
    '2 C.po(a=2)': "TypeError: C.po() missing 1 required positional argument: 'self'",
    '2 C.po(o, self=2)': ['self'],
    '2 C.po()': "TypeError: C.po() missing 1 required positional argument: 'self'",
    '2 o.po2(self=1)': "TypeError: C.po2() got some positional-only arguments passed as keyword arguments: 'self'",
    '2 o.po2(1, self=1)': "TypeError: C.po2() got some positional-only arguments passed as keyword arguments: 'self'",
    '2 C.po2(self=o)': "TypeError: C.po2() got some positional-only arguments passed as keyword arguments: 'self'",
    '2 C.po2(self=o, a=2)': "TypeError: C.po2() got some positional-only arguments passed as keyword arguments: 'self'",
    '2 C.po2(a=2)': "TypeError: C.po2() missing 1 required positional argument: 'self'",
    '2 C.po2(o, self=2)': "TypeError: C.po2() got some positional-only arguments passed as keyword arguments: 'self'",
    '2 C.po2()': "TypeError: C.po2() missing 2 required positional arguments: 'self' and 'a'",
    '2 o.ko(self=1)': "TypeError: C.ko() got multiple values for argument 'self'",
    '2 o.ko(1, self=1)': "TypeError: C.ko() got multiple values for argument 'self'",
    '2 C.ko(self=o)': 1,
    '2 C.ko(self=o, a=2)': "TypeError: C.ko() got an unexpected keyword argument 'a'",
    '2 C.ko(a=2)': "TypeError: C.ko() got an unexpected keyword argument 'a'",
    '2 C.ko(o, self=2)': "TypeError: C.ko() got multiple values for argument 'self'",
    '2 C.ko()': "TypeError: C.ko() missing 1 required positional argument: 'self'",
    '2 o.gen(self=1)': "TypeError: C.gen() got multiple values for argument 'self'",
    '2 o.gen(1, self=1)': "TypeError: C.gen() got multiple values for argument 'self'",
    '2 C.gen(self=o)': 'x',
    '2 C.gen(self=o, a=2)': 'x',
    '2 C.gen(a=2)': "TypeError: C.gen() missing 1 required positional argument: 'self'",
    '2 C.gen(o, self=2)': "TypeError: C.gen() got multiple values for argument 'self'",
    '2 C.gen()': "TypeError: C.gen() missing 2 required positional arguments: 'self' and 'a'",
    '2 direct n': "TypeError: C.n() got multiple values for argument 'self'",
    '2 direct fix': "TypeError: C.fix() got multiple values for argument 'self'",
    '2 direct fix2': "TypeError: C.fix() got multiple values for argument 'self'",
    '2 direct kw': "TypeError: C.kw() got multiple values for argument 'self'",
    '2 direct C.fix': 5,
    '2 direct C.fix2': 5,
    '2 init': "TypeError: C.__init__() got multiple values for argument 'self'",
    '2 call': "TypeError: C.__call__() got multiple values for argument 'self'",
    '2 c': "TypeError: C.c() got multiple values for argument 'cls'",
    '2 c2': "TypeError: C.c() got multiple values for argument 'cls'",
    '2 ck': "TypeError: C.ck() got multiple values for argument 'cls'",
    '2 o.ck': "TypeError: C.ck() got multiple values for argument 'cls'",
    '2 s': (3, 1),
    '2 s2': "TypeError: C.s() got multiple values for argument 'self'",
    '2 list': [4],
    '2 foreign': 1,
    '2 foreign int': 1,
    '2 foreign n': 'n',
    '2 D': 1,
    '2 D2': ('D', 1),
    '2 D kw': "TypeError: D.kw() got multiple values for argument 'self'",
    '2 D inherited': (1, None),
    'near appel': "TypeError: sp() got an unexpected keyword argument 'appel'. Did you mean 'apple'?",
    'near Apple': "TypeError: sp() got an unexpected keyword argument 'Apple'. Did you mean 'apple'?",
    'near aple': "TypeError: sp() got an unexpected keyword argument 'aple'. Did you mean 'apple'?",
    'near apples': "TypeError: sp() got an unexpected keyword argument 'apples'. Did you mean 'apple'?",
    'near pineapple': "TypeError: sp() got an unexpected keyword argument 'pineapple'",
    'near valu': "TypeError: sp() got an unexpected keyword argument 'valu'. Did you mean 'value'?",
    'near Value': "TypeError: sp() got an unexpected keyword argument 'Value'. Did you mean 'value'?",
    'near vALUE': "TypeError: sp() got an unexpected keyword argument 'vALUE'. Did you mean 'VALUE'?",
    'near c': "TypeError: S.c() got an unexpected keyword argument 'valeu'. Did you mean 'value'?",
    'near bb': "TypeError: sp() got an unexpected keyword argument 'bb'. Did you mean 'b'?",
    'near valuexx': "TypeError: sp() got an unexpected keyword argument 'valuexx'. Did you mean 'value'?",
    'near xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx': "TypeError: sp() got an unexpected keyword argument 'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'",
    'near applé': "TypeError: sp() got an unexpected keyword argument 'applé'. Did you mean 'apple'?",
    'near2 x': "TypeError: sp2() got some positional-only arguments passed as keyword arguments: 'x'",
    'near2 xyz': "TypeError: sp2() got an unexpected keyword argument 'xyz'. Did you mean 'xy'?",
    'near2 yx': "TypeError: sp2() got an unexpected keyword argument 'yx'",
    'near2 naïv': "TypeError: sp2() got an unexpected keyword argument 'naïv'. Did you mean 'naïve'?",
    'near2 naive': "TypeError: sp2() got an unexpected keyword argument 'naive'. Did you mean 'naïve'?",
    'near2 xx': "TypeError: sp2() got an unexpected keyword argument 'xx'. Did you mean 'xy'?",
    'near3 a': "TypeError: sp3() got an unexpected keyword argument 'a'. Did you mean 'ab'?",
    'near3 abcde': "TypeError: sp3() got an unexpected keyword argument 'abcde'. Did you mean 'abcd'?",
    'near3 acb': "TypeError: sp3() got an unexpected keyword argument 'acb'. Did you mean 'ab'?",
    'near3 abdc': "TypeError: sp3() got an unexpected keyword argument 'abdc'. Did you mean 'abc'?",
    'near3 bcd': "TypeError: sp3() got an unexpected keyword argument 'bcd'. Did you mean 'abcd'?",
    'near m': "TypeError: S.m() got an unexpected keyword argument 'valeu'. Did you mean 'value'?",
    'near C.m': "TypeError: S.m() got an unexpected keyword argument 'valeu'. Did you mean 'value'?",
    'near C.m self': "TypeError: S.m() got an unexpected keyword argument 'slef'",
    'near cd': "TypeError: S.cd() got an unexpected keyword argument 'valeu'. Did you mean 'value'?",
    'near s': "TypeError: S.s() got an unexpected keyword argument 'valeu'. Did you mean 'value'?",
    'near o.c': "TypeError: S.c() got an unexpected keyword argument 'valeu'. Did you mean 'value'?",
    'near none': "TypeError: S.none() got an unexpected keyword argument 'slef'",
    'near init': "TypeError: S.__init__() got an unexpected keyword argument 'widht'. Did you mean 'width'?",
    'near getattr': "TypeError: S.m() got an unexpected keyword argument 'valeu'. Did you mean 'value'?",
    'near direct': "TypeError: sp() got an unexpected keyword argument 'appel'. Did you mean 'apple'?",
    'near lambda': "TypeError: <lambda>.<locals>.<lambda>() got an unexpected keyword argument 'valeu'. Did you mean 'value'?",
    'near nested': "TypeError: sp4.<locals>.inner() got an unexpected keyword argument 'valeu'. Did you mean 'value'?",
    'surrogate': "TypeError: 'in <string>' requires string as left operand, not int",
    'module': "TypeError: argument of type 'module' is not a container or iterable",
    'function': "TypeError: argument of type 'function' is not a container or iterable",
    'class': "TypeError: argument of type 'type' is not a container or iterable",
    'instance': "TypeError: argument of type 'S' is not a container or iterable",
    'in class A': 'bool',
    'in class B': 'bool',
    'in class E': 'bool',
    'in class S': "TypeError: argument of type 'type' is not a container or iterable",
    'in class G': "TypeError: argument of type 'type' is not a container or iterable",
    'in class int': "TypeError: argument of type 'type' is not a container or iterable",
    'in class list': "TypeError: argument of type 'type' is not a container or iterable",
    'in class dict': "TypeError: argument of type 'type' is not a container or iterable",
    'in class type': "TypeError: argument of type 'type' is not a container or iterable",
    'in class M': "TypeError: argument of type 'type' is not a container or iterable",
    'in class object': "TypeError: argument of type 'type' is not a container or iterable",
    'in I1': "TypeError: argument of type 'I1' is not a container or iterable",
    'in I2': "TypeError: argument of type 'I2' is not a container or iterable",
    'in I3': 'ValueError: mine',
    'in I4': 'TypeError: late',
    'in I5': "TypeError: argument of type 'I5' is not a container or iterable",
    'in I6': "TypeError: argument of type 'I6' is not a container or iterable",
    'not in class': "TypeError: argument of type 'type' is not a container or iterable",
    'list class': "TypeError: 'type' object is not iterable",
}


def mismatches():
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        for k, v in r.items():
            print('    %r: %r,' % (k, v))
        sys.exit(0)
    for k in EXPECTED:
        print('%-4s %r: %r' % ('OK' if r.get(k) == EXPECTED[k] else 'DIFF', k, r.get(k)))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-4s %s is not in EXPECTED' % ('DIFF', extra))
