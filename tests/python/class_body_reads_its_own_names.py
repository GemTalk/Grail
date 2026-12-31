"""A class body reads the names it has bound itself, however it bound them (#3639).

``n += 1'' in a class body reads the global n and binds the result on the class, so
the next read there is the class's.  Grail kept reading the global.  A name bound in a
loop or an ``if'' was read from a base class too, which CPython never does, and a read
after ``del'' could raise AttributeError.  EXPECTED is CPython 3.14's answers.  Run
this file to compare.
"""

import enum

r = {}
d = 'gd'; n = 1; lst = [1]; cnt = 0


def show(label, f):
    try: v = f()
    except Exception as e: v = '%s: %s' % (type(e).__name__, e)
    r[label] = v


class K:
    d += 'x'
    r = d


show('module class', lambda: (K.r, K.d, d))


class K2:
    n += 1
    n += 1
    m = n


show('twice', lambda: (K2.m, K2.n, n))


class K3:
    lst += [2]
    x = lst is globals()['lst']


show('list', lambda: (K3.x, K3.lst, lst))


class K4:
    for i in range(3): cnt += i
    t = cnt


show('loop', lambda: (K4.t, K4.cnt, cnt))


class K5:
    def f(self): return n
    n += 5
    g = lambda self: n


show('methods', lambda: (K5().f(), K5().g(), K5.n))


def fn():
    e = 'le'
    class L:
        e += '!'
        r = e
    return L.r, L.e, e


show('in def', fn)


def fn2():
    class L:
        d += '!'
        r = d
        s = [d for _ in 'a']
    return L.r, L.d, L.s


show('in def, global', fn2)


def fn3():
    class L:
        global cnt
        cnt += 10
        r = cnt
    return L.r, hasattr(L, 'cnt'), cnt


show('global stmt', fn3)


def bad():
    class L:
        zz += 1
    return L


show('unbound', bad)


class K6:
    if n: n += 1
    try: n += 1
    finally: q = n


show('if/try', lambda: (K6.q, K6.n, n))
g = {'d': 'gd'}
exec("class K:\n    d += 'x'\n    r = d\nout = K.r, K.d, d", g)


show('exec', lambda: g['out'])


class B: n = 100


class K8(B):
    n += 1
    r = n


show('base is not asked', lambda: K8.r)


class K9:
    n: int = n + 1
    n *= 3
    r = n


show('own', lambda: K9.r)


class Outer:
    n += 1
    class Inner:
        n += 1
        r = n


show('nested', lambda: (Outer.n, Outer.Inner.r, n))


class P1:
    __n = 1
    __n += 1
    m = __n


show('private', lambda: P1.m)
__p = 5


class P2:
    __p = 0
    for _i in 'ab': __p += 2
    q = __p


show('private loop', lambda: (P2.q, sorted(k for k in vars(P2) if 'p' in k and not k.startswith('__'))))


class A1:
    n = 7
    n += 1
    def f(self): return self.n
    n *= 2
    t = n, [n for _ in 'a'], (lambda: n)()


show('attr', lambda: (A1.n, A1().f(), A1.t))


class A2:
    n = 7
    n += 1
    del n
    r = n


show('del', lambda: (A2.r, 'n' in vars(A2)))


class A3:
    n += 1
    del n
    n += 5
    r = n


show('del global', lambda: (A3.r, A3.n))


class A4:
    n += 1
    ns = sorted(k for k in locals() if k[0] != '_')
    m = n


show('locals', lambda: (A4.ns, A4.m))


class A5:
    def deco(f): return f
    n += 1
    @property
    def n2(self): return 3
    @deco
    def g(self, k=n): return k


show('default', lambda: A5().g())
base = 1


class Co(enum.Enum):
    A = base
    base += 1
    B = base


show('enum', lambda: [(m.name, m.value) for m in Co])


def fnn():
    n = 'local'
    class L:
        nonlocal n
        n += '!'
        r = n
    return n, L.r, hasattr(L, 'n')


show('nonlocal', fnn)


def fp(x):
    class L:
        x = x if 0 else 3
        x += 1
        r = x
    return L.r


show('param', lambda: fp(1))


class C1(B):
    for _i in 'ab': n = n + 1
    r = n


show('loop, base has it', lambda: C1.r)


class C2:
    n = 7
    if n: n = 8
    r = n
    del n
    q = n
    for n in (20, 21): pass
    s = n


show('conditional, del', lambda: (C2.r, C2.q, C2.s))


class C3(B):
    if not B: n = 5
    r = n


show('branch not run, base has it', lambda: C3.r)


class C4:
    n = classmethod(lambda c: 1)
    if 1: k = n
    w = type(k).__name__, type(n).__name__


show('raw', lambda: C4.w)


class MC(type):
    def __prepare__(name, bases): return {'n': 50}


class C5(metaclass=MC):
    n += 1
    r = n


show('prepare', lambda: C5.r)


EXPECTED = {
    'module class': ('gdx', 'gdx', 'gd'),
    'twice': (3, 3, 1),
    'list': (True, [1, 2], [1, 2]),
    'loop': (3, 3, 0),
    'methods': (1, 1, 6),
    'in def': "NameError: name 'e' is not defined",
    'in def, global': ('gd!', 'gd!', ['gd']),
    'global stmt': (10, False, 10),
    'unbound': "NameError: name 'zz' is not defined",
    'if/try': (3, 3, 1),
    'exec': ('gdx', 'gdx', 'gd'),
    'base is not asked': 2,
    'own': 6,
    'nested': (2, 2, 1),
    'private': 2,
    'private loop': (4, ['_P2__p']),
    'attr': (16, 16, (16, [1], 1)),
    'del': (1, False),
    'del global': (6, 6),
    'locals': (['n'], 2),
    'default': 2,
    'enum': [('A', 1), ('base', 2)],
    'nonlocal': ('local!', 'local!', False),
    'param': 4,
    'loop, base has it': 3,
    'conditional, del': (8, 1, 21),
    'branch not run, base has it': 1,
    'raw': ('classmethod', 'classmethod'),
    'prepare': 51,
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
