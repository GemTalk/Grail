# A class body that uses its own defs: it calls a decorated one (#2643), binds
# one's name again (#2642), and replaces one it has used by a later def (#2452).
import abc, asyncio, contextlib, dataclasses, enum, functools, inspect, sys, typing
r = {}
section = ''


def t(name, fn):
    try:
        value = fn()
    except Exception as e:
        value = '%s: %s' % (type(e).__name__, e)
    r[section + ' ' + name] = value


section = 'call'
def deco(f):
    def w(*a, **k): return ('decorated', f(*a, **k))
    return w
def wrapped(f):
    @functools.wraps(f)
    def w(*a, **k): return ('wrapped', f(*a, **k))
    return w
class C:
    @deco
    def j(x): return x
    four = j(1)
    five = j(2)
    six = [i for i in (j(1), j(2))]
    seven = (lambda: 7)()
    @deco
    @wrapped
    def k(x, y=3): return (x, y)
    eight = k(8)
    nine = k(9, y=1)
    ten = (lambda f: f(10))(k)
    def plain(x): return x
    eleven = plain(11)
    @functools.lru_cache
    def cached(x): return x * 2
    twelve = cached(6)
    info = cached.cache_info().misses
    if True:
        @deco
        def inif(x): return x
        thirteen = inif(13)
    def uses(a=j(5)): return a
    @staticmethod
    def st(x): return x
    fourteen = st(14)
    @deco
    def late(x): return x
    late2 = late
    def late(x): return ('second', x)
    fifteen = late(15)
    sixteen = late2(16)
for n in ('four', 'five', 'six', 'eight', 'nine', 'ten', 'eleven', 'twelve', 'info', 'thirteen', 'fourteen', 'fifteen', 'sixteen'):
    t(n, lambda: getattr(C, n))
t('uses', lambda: C().uses.__defaults__)
class D:
    @deco
    def d(self): return 'd'
    d = d
    e = d
    @deco
    def m(self, x=1): return ('m', x)
    m = wrapped(m)
    def p(self): return 'p'
    p = p
    q = p
    p = deco(p)
    @deco
    def s(self): return 's'
    s2 = s = s
    @wrapped
    def n(self): return 'n'
    n = (n)
    def own(self): return self.d(), self.m(5), self.n()
    @property
    def pr(self): return 'pr'
    pr = pr
    @classmethod
    def cm(cls): return cls.__name__
    cm = cm
    @staticmethod
    def sm(): return 'sm'
    sm = sm
    def tw(self): return 'tw'
    tw, tx = tw, tw
    @deco
    def u(self): return 'u'
    u, v = u, u
    @deco
    def g(self): return 'g'
    g = g if True else None
    @deco
    def h(self): return 'h'
    for h in [h]: pass
    @deco
    def w1(self): return 'w1'
    (w1 := w1)
    @deco
    def i(self): return 'i'
    if True:
        i = i
o = D()
for n in ('d', 'e', 'm', 'p', 'q', 's', 's2', 'n', 'own', 'cm', 'sm', 'tw', 'tx', 'u', 'v', 'g', 'h', 'w1', 'i'):
    t('o.' + n, lambda: getattr(o, n)())
t('pr', lambda: o.pr)
t('direct', lambda: (o.d(), o.e(), o.m(3), o.g(), o.i(), o.u(), o.h(), o.w1()))
t('class', lambda: (D.d(o), D.e(o), D.m(o, 3), D.u(o)))
class Sub(D):
    def d(self): return ('sub', super().d())
t('sub', lambda: (Sub().d(), Sub().e()))
def fn():
    class L:
        @deco
        def j(x): return x
        four = j(1)
        @deco
        def d(self): return 'd'
        d = d
        e = d
    return L.four, L().d(), L().e()
t('local', fn)
def make(wr):
    class M:
        @wr
        def j(x): return x
        four = j(1)
        j = j
    return M.four, M().j.__name__
t('make', lambda: make(deco)); t('make2', lambda: make(wrapped))
section = 'bind'
def deco(f):
    def w(*a, **k): return ('decorated', f(*a, **k))
    return w
log = []
def noisy(f):
    log.append(f.__name__); return f
class B1:
    def p(self): return 'p'
    p = p
    p = deco(p)
class B2:
    def p(self): return 'p'
    q = p
    p = deco(p)
class B3:
    def p(self): return 'p'
    p = deco(p)
    p = p
class B4:
    def p(self): return 'p'
    p = p
    q = p
    p = deco(p)
class B5:
    def p(self): return 'p'
    p = deco(p)
    p = deco(p)
class B6:
    @deco
    def p(self): return 'p'
    p = deco(p)
    q = p
    p = deco(p)
class B7:
    @deco
    def p(self): return 'p'
    p = 5
class B8:
    @noisy
    def p(self): return 'p'
    p = None
class B9:
    def p(self): return 'p'
    p = p
    p = 7
for c in (B1, B2, B3, B4, B5, B6): t(c.__name__, lambda: (c().p(), c().q() if hasattr(c, 'q') else None))
t('B7', lambda: (B7.p, B8.p, B9.p, log))
class E1:
    @deco
    def f(x): return x
    g = f
    def f(x): return ('second', x)
class E2:
    def f(x): return x
    g = f
    def f(x): return ('second', x)
class E3:
    @noisy
    def f3(x): return x
    def f3(x): return ('second', x)
class E4:
    def f(x): return ('first', x)
    v = f(1)
    def f(x): return ('second', x)
    w = f(2)
class E5:
    @deco
    def f(x): return ('first', x)
    v = f(1)
    @deco
    def f(x): return ('second', x)
    w = f(2)
for c in (E1, E2): t(c.__name__, lambda: (c.g(1), c.f(2)))
t('E3', lambda: log); t('E4', lambda: (E4.v, E4.w, E4.f(3))); t('E5', lambda: (E5.v, E5.w, E5.f(3)))
section = 'shapes'
def deco(f):
    @functools.wraps(f)
    def w(*a, **k): return ('decorated', f(*a, **k))
    return w
log = []
def noisy(f):
    log.append(f.__qualname__); return f
class M:
    def h(self): return 1
    h.first = 1
    def h(self): return 2
    h.second = 2
t('M', lambda: (getattr(M.h, 'first', None), getattr(M.h, 'second', None), M().h()))
class C:
    def m(self): return 'first'
    first = m
    def m(self): return 'second'
t('C', lambda: (C().first(), C().m(), C.first is C.m, C.first.__name__, C.first.__qualname__, list(C.__dict__)))
class D:
    @staticmethod
    def m(): return 'static first'
    first = m
    def m(self): return D.first()
t('D', lambda: (D().m(), D().first(), type(D.__dict__['m']).__name__, type(D.__dict__['first']).__name__))
class D2:
    @classmethod
    def m(cls): return cls.__name__
    first = m
    @staticmethod
    def m(): return 'static'
t('D2', lambda: (D2.m(), D2().m(), D2.first(), D2().first()))
class D3:
    def m(self): return 'plain'
    first = m
    @classmethod
    def m(cls): return cls.__name__
t('D3', lambda: (D3.m(), D3().m(), D3().first()))
class D4:
    @noisy
    def m(self): return 'plain'
    @property
    def m(self): return 'prop'
t('D4', lambda: (D4().m, type(D4.__dict__['m']).__name__))
class D5:
    @noisy
    def m(self): return 'one'
    def m(self, x): return 'two', x
t('D5', lambda: D5().m(3)); t('D5b', lambda: D5().m())
class O:
    @typing.overload
    def f(self, x: int) -> int: ...
    @typing.overload
    def f(self, x: str) -> str: ...
    def f(self, x): return x
t('O', lambda: (O().f(3), O().f('a')))
class P:
    @property
    def x(self): return self._x
    @x.setter
    def x(self, v): self._x = v
    @x.deleter
    def x(self): self._x = None
    y = x
p = P(); p.x = 4
t('P', lambda: (p.x, p.y, P.x is P.y))
class P2:
    @property
    def x(self): return 1
    got = x.fget
    @property
    def x(self): return 2
t('P2', lambda: (P2().x, P2.got(P2())))
class S:
    @functools.singledispatchmethod
    def f(self, x): return 'any'
    @f.register
    def g(self, x: int): return 'int'
    @f.register
    def g(self, x: str): return 'str'
    h = f
t('S', lambda: (S().f(1), S().f('a'), S().f(1.0)))
class Priv:
    @deco
    def __j(x): return x
    four = __j(4)
    __j = __j
    def get(self): return self.__j()
t('Priv', lambda: (Priv.four, type(Priv().get()).__name__))
class Names:
    def __set_name__(self, o, n): log.append(n)
def make(f): return Names()
class N:
    @make
    def a(self): pass
    a = a
    @make
    def b(self): pass
    c = b
t('N', lambda: log[-4:])
class E2(enum.Enum):
    def up(x): return x * 2
    A = up(1)
    B = up(2)
t('E2', lambda: (str(list(E2)), hasattr(E2, 'up')))
class Ab(abc.ABC):
    @abc.abstractmethod
    def f(self): ...
    f = f
    @abc.abstractmethod
    def g(self): ...
    def g(self): return 'g'
t('Ab', lambda: sorted(Ab.__abstractmethods__))
@dataclasses.dataclass
class DC:
    def default(x=3): return x
    a: int = default(7)
    b: int = default(8)
t('DC', lambda: repr(DC()))
class Ctx:
    @contextlib.contextmanager
    def cm(x): yield x
    with cm(5) as got: inner = got
t('Ctx', lambda: Ctx.inner)
class Gen:
    def g(n):
        for i in range(n): yield i
    vals = list(g(3))
    async def co(x): return x
    res = asyncio.run(co(9))
t('Gen', lambda: (Gen.vals, Gen.res))
def outer(k):
    class L:
        @deco
        def f(self): return 'f', k
        f = f
        g = f
        @deco
        def f(self): return 'f2', k
        def n(x): return x, k
        v = n(1)
    return L
t('L', lambda: (outer(1)().f(), outer(2)().g(), outer(3).v))
class Base:
    def m(self): return 'base'
class Sub(Base):
    @deco
    def m(self): return 'sub', super().m()
    alias = m
    def m(self): return 'sub2', super().m(), __class__.__name__
t('Sub', lambda: (Sub().m(), Sub().alias()))
class Dunder:
    @deco
    def __len__(self): return 3
    size = __len__
    def __len__(self): return 4
    @deco
    def __call__(self, x): return x
    __call__ = __call__
    def __eq__(self, o): return True
    __ne__ = __eq__
    def __eq__(self, o): return False
    __hash__ = None
t('Dunder', lambda: (len(Dunder()), Dunder().size(), Dunder()(1), Dunder() != 1, Dunder() == 1))
class Call:
    @property
    def p(self): return 1
    try: p(1)
    except TypeError as e: msg = str(e)
    @staticmethod
    def s(*a, **k): return a, k
    sv = s(1, *(2, 3), x=4, **{'y': 5})
t('Call', lambda: (Call.msg, Call.sv))
class Three:
    def f(self): return 1
    a = f
    def f(self): return 2
    b = f
    def f(self): return 3
t('Three', lambda: (Three().a(), Three().b(), Three().f(), list(Three.__dict__)))
class Kw:
    def f(self, a, b=2, *c, d=4, **e): return a, b, c, d, e
    g = f
    def f(self, a): return a
t('Kw', lambda: (Kw().g(1), Kw().g(1, 3, 5, d=6, z=7), Kw().f(8)))
t('Kw2', lambda: Kw().g())
class Nest:
    def f(self): return 'f'
    class In:
        v = 1
    f = functools.partialmethod(f)
t('Nest', lambda: Nest().f())
class Marks:
    @deco
    def f(self): return 'f'
    f.mark = 1
    @staticmethod
    def s(): return 's'
    s.mark = 2
    def __pr(self): return 'pr'
    __pr.mark = 3
    got = __pr.mark
    @property
    def x(self): return 1
    try: x.mark = 4
    except AttributeError as e: msg = str(e)
t('Marks', lambda: (Marks.f.mark, Marks().f(), Marks.s.mark, Marks.got, hasattr(Marks.f.__wrapped__, 'mark')))
t('Marks2', lambda: Marks.msg)
t('log', lambda: log)
section = 'replace'
class R1:
    @property
    def m(self): return 'prop'
    def m(self): return 'def'
t('R1', lambda: (R1().m(), type(R1.__dict__['m']).__name__))
class R2:
    def m(self): return 'def'
    @property
    def m(self): return 'prop'
t('R2', lambda: (R2().m, type(R2.__dict__['m']).__name__))
class R3:
    @property
    def m(self): return 'one'
    @property
    def m(self): return 'two'
t('R3', lambda: (R3().m, type(R3.__dict__['m']).__name__))
class R4:
    @property
    def m(self): return 'one'
    old = m
    def m(self): return 'two'
t('R4', lambda: (R4().old, R4().m()))
class R6:
    def f(self): return [x for x in (1, 2)]
    fs = [f, f]
    def f(self): return 'second'
t('R6', lambda: (R6.fs[0](R6()), R6().f()))
class R7:
    def f(self): return 'one'
    if True:
        g = f
        def f(self): return 'two'
    h = f
    def f(self): return 'three'
t('R7', lambda: (R7().g(), R7().h(), R7().f()))
class R8:
    def f(self): 'doc one'; return 'one'
    d = f.__doc__, f.__name__, f.__code__.co_firstlineno
    def f(self): 'doc two'; return 'two'
    e = f.__doc__, f.__code__.co_firstlineno
t('R8', lambda: (R8.d, R8.e, R8.f.__doc__))
class R9:
    def f(self, a, b=1): return 1
    s = str(inspect.signature(f))
    def f(self, c): return 2
t('R9', lambda: (R9.s, str(inspect.signature(R9.f))))

EXPECTED = {
    'call four': ('decorated', 1),
    'call five': ('decorated', 2),
    'call six': [('decorated', 1), ('decorated', 2)],
    'call eight': ('decorated', ('wrapped', (8, 3))),
    'call nine': ('decorated', ('wrapped', (9, 1))),
    'call ten': ('decorated', ('wrapped', (10, 3))),
    'call eleven': 11,
    'call twelve': 12,
    'call info': 1,
    'call thirteen': ('decorated', 13),
    'call fourteen': 14,
    'call fifteen': ('second', 15),
    'call sixteen': ('decorated', 16),
    'call uses': (('decorated', 5),),
    'call o.d': ('decorated', 'd'),
    'call o.e': ('decorated', 'd'),
    'call o.m': ('wrapped', ('decorated', ('m', 1))),
    'call o.p': ('decorated', 'p'),
    'call o.q': 'p',
    'call o.s': ('decorated', 's'),
    'call o.s2': ('decorated', 's'),
    'call o.n': ('wrapped', 'n'),
    'call o.own': (('decorated', 'd'), ('wrapped', ('decorated', ('m', 5))), ('wrapped', 'n')),
    'call o.cm': 'D',
    'call o.sm': 'sm',
    'call o.tw': 'tw',
    'call o.tx': 'tw',
    'call o.u': ('decorated', 'u'),
    'call o.v': ('decorated', 'u'),
    'call o.g': ('decorated', 'g'),
    'call o.h': ('decorated', 'h'),
    'call o.w1': ('decorated', 'w1'),
    'call o.i': ('decorated', 'i'),
    'call pr': 'pr',
    'call direct': (('decorated', 'd'), ('decorated', 'd'), ('wrapped', ('decorated', ('m', 3))), ('decorated', 'g'), ('decorated', 'i'), ('decorated', 'u'), ('decorated', 'h'), ('decorated', 'w1')),
    'call class': (('decorated', 'd'), ('decorated', 'd'), ('wrapped', ('decorated', ('m', 3))), ('decorated', 'u')),
    'call sub': (('sub', ('decorated', 'd')), ('decorated', 'd')),
    'call local': (('decorated', 1), ('decorated', 'd'), ('decorated', 'd')),
    'call make': (('decorated', 1), 'w'),
    'call make2': (('wrapped', 1), 'j'),
    'bind B1': (('decorated', 'p'), None),
    'bind B2': (('decorated', 'p'), 'p'),
    'bind B3': (('decorated', 'p'), None),
    'bind B4': (('decorated', 'p'), 'p'),
    'bind B5': (('decorated', ('decorated', 'p')), None),
    'bind B6': (('decorated', ('decorated', ('decorated', 'p'))), ('decorated', ('decorated', 'p'))),
    'bind B7': (5, None, 7, ['p', 'f3']),
    'bind E1': (('decorated', 1), ('second', 2)),
    'bind E2': (1, ('second', 2)),
    'bind E3': ['p', 'f3'],
    'bind E4': (('first', 1), ('second', 2), ('second', 3)),
    'bind E5': (('decorated', ('first', 1)), ('decorated', ('second', 2)), ('decorated', ('second', 3))),
    'shapes M': (None, 2, 2),
    'shapes C': ('first', 'second', False, 'm', 'C.m', ['__module__', '__firstlineno__', 'm', 'first', '__static_attributes__', '__dict__', '__weakref__', '__doc__']),
    'shapes D': ('static first', 'static first', 'function', 'staticmethod'),
    'shapes D2': ('static', 'static', 'D2', 'D2'),
    'shapes D3': ('D3', 'D3', 'plain'),
    'shapes D4': ('prop', 'property'),
    'shapes D5': ('two', 3),
    'shapes D5b': "TypeError: D5.m() missing 1 required positional argument: 'x'",
    'shapes O': (3, 'a'),
    'shapes P': (4, 4, True),
    'shapes P2': (2, 1),
    'shapes S': ('int', 'str', 'any'),
    'shapes Priv': (('decorated', 4), 'tuple'),
    'shapes N': ['D5.m', 'a', 'b', 'c'],
    'shapes E2': ('[<E2.A: 2>, <E2.B: 4>]', True),
    'shapes Ab': ['f'],
    'shapes DC': 'DC(a=7, b=8)',
    'shapes Ctx': 5,
    'shapes Gen': ([0, 1, 2], 9),
    'shapes L': (('decorated', ('f2', 1)), ('decorated', ('f', 2)), (1, 3)),
    'shapes Sub': (('sub2', 'base', 'Sub'), ('decorated', ('sub', 'base'))),
    'shapes Dunder': (4, ('decorated', 3), ('decorated', 1), True, False),
    'shapes Call': ("'property' object is not callable", ((1, 2, 3), {'x': 4, 'y': 5})),
    'shapes Three': (1, 2, 3, ['__module__', '__firstlineno__', 'f', 'a', 'b', '__static_attributes__', '__dict__', '__weakref__', '__doc__']),
    'shapes Kw': ((1, 2, (), 4, {}), (1, 3, (5,), 6, {'z': 7}), 8),
    'shapes Kw2': "TypeError: Kw.f() missing 1 required positional argument: 'a'",
    'shapes Nest': 'f',
    'shapes Marks': "AttributeError: 'function' object has no attribute 'mark'",
    'shapes Marks2': "'property' object has no attribute 'mark' and no __dict__ for setting new attributes",
    'shapes log': ['D4.m', 'D5.m', 'a', 'b', 'c'],
    'replace R1': ('def', 'function'),
    'replace R2': ('prop', 'property'),
    'replace R3': ('two', 'property'),
    'replace R4': ('one', 'two'),
    'replace R6': ([1, 2], 'second'),
    'replace R7': ('one', 'two', 'three'),
    'replace R8': (('doc one', 'f', 455), ('doc two', 457), 'doc two'),
    'replace R9': ('(self, a, b=1)', '(self, c)'),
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
