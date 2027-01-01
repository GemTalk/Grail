# Fixture for CaughtExceptionCodeTestCase: a traceback through a def whose try or
# with caught the exception names that def's own code object (#1771).
#
# Each row is (line within the def, co_qualname, co_name, whether it is the def's
# own __code__) for the frames under the call.  EXPECTED is CPython 3.14.8's.
import functools
import sys

r = {}


def deco(f):
    return f


def wrap(f):
    @functools.wraps(f)
    def w(*a, **k): return f(*a, **k)
    return w
def tbs(f, real=None):
    try: f()
    except BaseException as e:
        out = []; tb = e.__traceback__.tb_next
        while tb:
            c = tb.tb_frame.f_code
            out.append((tb.tb_lineno - c.co_firstlineno, c.co_qualname, c.co_name, c is real)); tb = tb.tb_next
        return out
def reraise():
    try: 1 / 0
    except ZeroDivisionError: raise
def outer():
    def inner():
        try: 1 / 0
        except ZeroDivisionError: raise
    return inner
def outer_plain():
    def inner(): 1 / 0
    return inner
def same_name():
    def same_name():
        try: 1 / 0
        except ZeroDivisionError: raise
    return same_name
@deco
@deco
def decorated():
    try: 1 / 0
    except ZeroDivisionError: raise
@wrap
def wrapped():
    try: 1 / 0
    except ZeroDivisionError: raise
class K:
    def m(self):
        try: 1 / 0
        except ZeroDivisionError: raise
    def w(self):
        with open(__file__) as f: 1 / 0
    def nested(self):
        def go():
            try: 1 / 0
            except ZeroDivisionError: raise
        return go
    @deco
    def d(self):
        try: 1 / 0
        except ZeroDivisionError: raise
    @staticmethod
    def s():
        try: 1 / 0
        except ZeroDivisionError: raise
    @classmethod
    def c(cls):
        try: 1 / 0
        except ZeroDivisionError: raise
    @property
    def p(self):
        try: 1 / 0
        except ZeroDivisionError: raise
    def star(self):
        try: raise ExceptionGroup('g', [ValueError(1), KeyError(2)])
        except* ValueError: raise
    def fin(self):
        try: 1 / 0
        finally: self.x = 1
    def gen(self):
        try:
            yield 1 / 0
        except ZeroDivisionError: raise
    def rec(self, n=2):
        try:
            if n: self.rec(n - 1)
            else: 1 / 0
        except ZeroDivisionError: raise
    class In:
        def m(self):
            try: 1 / 0
            except ZeroDivisionError: raise
    async def co(self):
        try: 1 / 0
        except ZeroDivisionError: raise
    def __call__(self):
        try: 1 / 0
        except ZeroDivisionError as e: raise KeyError(1) from e
    def handled(self):
        try: 1 / 0
        except ZeroDivisionError as e:
            c = e.__traceback__.tb_frame.f_code
            return c is K.handled.__code__, c.co_qualname, sys._getframe().f_code is c
class Sub(K):
    def m(self):
        try: super().m()
        except ZeroDivisionError: raise
def local_class():
    class L:
        def m(self):
            try: 1 / 0
            except ZeroDivisionError: raise
    return L
k = K(); L = local_class()
i, ip, sn = outer(), outer_plain(), same_name()
n = k.nested()
for name, f, real in [('reraise', reraise, reraise), ('inner', i, i), ('inner plain', ip, ip), ('same', sn, sn), ('decorated', decorated, decorated),
        ('wrapped', wrapped, wrapped.__wrapped__), ('m', k.m, K.m), ('w', k.w, K.w), ('nested', n, n), ('d', k.d, K.d), ('s', K.s, K.s), ('c', K.c, K.c.__func__),
        ('p', lambda: k.p, K.__dict__['p'].fget), ('star', k.star, K.star), ('fin', k.fin, K.fin), ('gen', lambda: list(k.gen()), K.gen), ('rec', k.rec, K.rec),
        ('In.m', K.In().m, K.In.m), ('co', lambda: k.co().send(None), K.co), ('call', k, K.__call__), ('sub', Sub().m, Sub.m), ('L', L().m, L.m)]:
    r[name] = tbs(f, real.__code__)
r['handled'] = k.handled()
exec("class X:\n    def m(self):\n        try: 1/0\n        except ZeroDivisionError: raise\nr['exec method'] = tbs(X().m, X.m.__code__)\ndef g():\n    try: 1/0\n    except ZeroDivisionError: raise\nr['exec def'] = tbs(g, g.__code__)")

EXPECTED = {
    'reraise': [(1, 'reraise', 'reraise', True)],
    'inner': [(1, 'outer.<locals>.inner', 'inner', True)],
    'inner plain': [(0, 'outer_plain.<locals>.inner', 'inner', True)],
    'same': [(1, 'same_name.<locals>.same_name', 'same_name', True)],
    'decorated': [(3, 'decorated', 'decorated', True)],
    'wrapped': [(1, 'wrap.<locals>.w', 'w', False), (2, 'wrapped', 'wrapped', True)],
    'm': [(1, 'K.m', 'm', True)],
    'w': [(1, 'K.w', 'w', True)],
    'nested': [(1, 'K.nested.<locals>.go', 'go', True)],
    'd': [(2, 'K.d', 'd', True)],
    's': [(2, 'K.s', 's', True)],
    'c': [(2, 'K.c', 'c', True)],
    'p': [(0, '<lambda>', '<lambda>', False), (2, 'K.p', 'p', True)],
    'star': [(1, 'K.star', 'star', True)],
    'fin': [(1, 'K.fin', 'fin', True)],
    'gen': [(0, '<lambda>', '<lambda>', False), (2, 'K.gen', 'gen', True)],
    'rec': [(2, 'K.rec', 'rec', True), (2, 'K.rec', 'rec', True), (3, 'K.rec', 'rec', True)],
    'In.m': [(1, 'K.In.m', 'm', True)],
    'co': [(0, '<lambda>', '<lambda>', False), (1, 'K.co', 'co', True)],
    'call': [(2, 'K.__call__', '__call__', True)],
    'sub': [(1, 'Sub.m', 'm', True), (1, 'K.m', 'm', False)],
    'L': [(1, 'local_class.<locals>.L.m', 'm', True)],
    'handled': (True, 'K.handled', True),
    'exec method': [(1, 'X.m', 'm', True)],
    'exec def': [(1, 'g', 'g', True)],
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
