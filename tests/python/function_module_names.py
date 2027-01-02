import collections
import enum
import functools
import sys
import threading

r = {}
ME = __name__


def mod(*fs):
    return ['ME' if f.__module__ == ME else f.__module__ for f in fs]


SOURCE = '''
class Q:
    def m(self): pass
    @staticmethod
    def s(): pass
    @classmethod
    def c(cls): pass
    @property
    def p(self): pass
    l = lambda self: 0
    def outer(self):
        def inner(): pass
        class R:
            def rm(self): pass
        return inner, R, lambda: 0
    async def co(self): pass
    def gen(self): yield
def f(): pass
def of():
    def nested(): pass
    class S:
        def sm(self): pass
    return nested, S, lambda: 0
lam = lambda: 0
'''


def in_exec(g):
    exec(SOURCE, g)
    Q = g['Q']
    q = Q()
    inner, R, lam = q.outer()
    nested, S, lam2 = g['of']()

    def wrapper(): pass
    functools.update_wrapper(wrapper, g['f'])
    return {
        'classes': mod(Q, R, S), 'their reprs': [repr(Q), repr(S)],
        'methods': mod(Q.m, q.m, Q.s, Q.c, Q.p.fget, Q.co, Q.gen, R.rm, S.sm, Q.m.__get__(q)),
        'functions': mod(Q.l, inner, lam, g['f'], g['of'], nested, lam2, g['lam'], wrapper),
        'evaluated': eval('(lambda: 0).__module__', g),
        'globals': [x.__globals__ is g for x in (Q.m, q.m, Q.s, Q.c, R.rm, g['f'], g['lam'])]}


r['globals without a __name__'] = in_exec({})
r['globals with one'] = in_exec({'__name__': 'named'})
r['globals whose __name__ is None'] = in_exec({'__name__': None})


# A class that names another module does not move its functions.
class C:
    def before(self): pass
    __module__ = 'elsewhere'

    def m(self): pass
    l = lambda self: 0

    @staticmethod
    def s(): pass

    @classmethod
    def c(cls): pass


r['__module__ in the body'] = mod(C, C.before, C.m, C().m, C.l, C.s, C.c, C.__dict__['c'].__func__)
C.__module__ = 'later'
r['__module__ assigned later'] = mod(C, C.before, C.m, C().m, C.s, C.c)
C.__module__ = None
r['and again'] = mod(C, C.m, C().m)
r['their globals'] = [f.__globals__ is globals() for f in (C.m, C().m, C.s, C.c)]


def moved(cls):
    cls.__module__ = 'moved'
    return cls


@moved
class V:
    def m(self): pass

    class In:
        def im(self): pass


class W(V):
    def k(self): pass


r['by a decorator'] = mod(V, V.m, V.In, V.In.im, W, W.m, W().m, W().k)


# A method is its definer's, whatever class it is read through.
class T(threading.Thread):
    def own(self): pass


class Ch(collections.ChainMap): pass


class E(enum.Enum):
    A = 1

    def m(self): pass


t = T()
r['inherited from another module'] = mod(t.start, T.start, t.own, super(T, t).start,
                                         Ch.fromkeys, Ch().fromkeys, Ch().new_child, Ch.new_child)
r['and its globals'] = [t.start.__globals__ is vars(threading), T.start.__globals__ is vars(threading),
                        Ch.fromkeys.__globals__ is vars(collections), t.own.__globals__ is globals()]
r['an enum member'] = mod(E.m, E.A.m)
g = {'V': V, '__name__': 'x'}
exec('class X(V):\n def own(self): pass', g)
X = g['X']
r['inherited by a class of other globals'] = (
    mod(X, X.m, X().m, X.own), X.m.__globals__ is globals(), X().m.__globals__ is globals(),
    X.own.__globals__ is g)
made = type('Made', (), {'f': lambda s: 1, 'g': T.own, '__module__': 'zz'})
r['a class made by type()'] = mod(made, made.f, made.g, made().g)

EXPECTED = {
    'globals without a __name__': {'classes': ['builtins', 'builtins', 'builtins'], 'their reprs': ["<class 'Q'>", "<class 'S'>"], 'methods': [None, None, None, None, None, None, None, None, None, None], 'functions': [None, None, None, None, None, None, None, None, None], 'evaluated': None, 'globals': [True, True, True, True, True, True, True]},
    'globals with one': {'classes': ['named', 'named', 'named'], 'their reprs': ["<class 'named.Q'>", "<class 'named.of.<locals>.S'>"], 'methods': ['named', 'named', 'named', 'named', 'named', 'named', 'named', 'named', 'named', 'named'], 'functions': ['named', 'named', 'named', 'named', 'named', 'named', 'named', 'named', 'named'], 'evaluated': 'named', 'globals': [True, True, True, True, True, True, True]},
    'globals whose __name__ is None': {'classes': [None, None, None], 'their reprs': ["<class 'Q'>", "<class 'S'>"], 'methods': [None, None, None, None, None, None, None, None, None, None], 'functions': [None, None, None, None, None, None, None, None, None], 'evaluated': None, 'globals': [True, True, True, True, True, True, True]},
    '__module__ in the body': ['elsewhere', 'ME', 'ME', 'ME', 'ME', 'ME', 'ME', 'ME'],
    '__module__ assigned later': ['later', 'ME', 'ME', 'ME', 'ME', 'ME'],
    'and again': [None, 'ME', 'ME'],
    'their globals': [True, True, True, True],
    'by a decorator': ['moved', 'ME', 'ME', 'ME', 'ME', 'ME', 'ME', 'ME'],
    'inherited from another module': ['threading', 'threading', 'ME', 'threading', 'collections', 'collections', 'collections', 'collections'],
    'and its globals': [True, True, True, True],
    'an enum member': ['ME', 'ME'],
    'inherited by a class of other globals': (['x', 'ME', 'ME', 'x'], True, True, True),
    'a class made by type()': ['zz', 'ME', 'ME', 'ME'],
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
