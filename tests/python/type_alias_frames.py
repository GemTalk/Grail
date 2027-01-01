# Fixture for TypeAliasFramesTestCase: a type alias's value is computed in a
# frame of its own, named for the alias (#2568).
#
# A generic alias at module level is left out: on the IR arm its frame has no
# columns.  EXPECTED is CPython 3.14.8's.
import sys
import traceback

r = {}


def boom():
    raise KeyError('v')


type X = boom()
type Long = [
    1,
    boom()]


class C:
    type Y = boom()
    type Z = [
        1,
        boom()]
    type G[T] = boom()


def f():
    a = 3
    type W = a / 0
    type V = a
    type H[T] = (T, boom())
    return W, V, H


def caller():
    c = sys._getframe(1).f_code
    return c.co_name, c.co_qualname, c.co_firstlineno, c.co_argcount, c.co_posonlyargcount, c.co_varnames


type Q = caller()


class CQ:
    type Q = caller()


def fq():
    type Q = caller()
    return Q


W, V, H = f()
for name, alias in ('X', X), ('Long', Long), ('C.Y', C.Y), ('C.Z', C.Z), ('C.G', C.G), ('W', W), ('H', H):
    try:
        alias.__value__
    except Exception as e:
        r[name] = [(s.name, s.lineno, s.end_lineno, s.colno, s.end_colno)
                   for s in traceback.extract_tb(e.__traceback__)][1:]
r['codes'] = (Q.__value__, CQ.Q.__value__, fq().__value__)
r['value'] = (V.__value__, repr(V), X.__name__, X.__module__ == __name__)
type R = list[R] | None
r['recursive'] = str(R.__value__)
type S = lambda: 3
r['lambda'] = (S.__value__(), S.evaluate_value(1)())
type Lazy = not_yet
try:
    Lazy.__value__
except NameError as e:
    r['before'] = str(e)
not_yet = 5
r['after'] = Lazy.__value__

EXPECTED = {
    'X': [('X', 16, 16, 9, 15), ('boom', 13, 13, 4, 23)],
    'Long': [('Long', 19, 19, 4, 10), ('boom', 13, 13, 4, 23)],
    'C.Y': [('Y', 23, 23, 13, 19), ('boom', 13, 13, 4, 23)],
    'C.Z': [('Z', 26, 26, 8, 14), ('boom', 13, 13, 4, 23)],
    'C.G': [('G', 27, 27, 16, 22), ('boom', 13, 13, 4, 23)],
    'W': [('W', 32, 32, 13, 18)],
    'H': [('H', 34, 34, 20, 26), ('boom', 13, 13, 4, 23)],
    'codes': (('Q', 'Q', 43, 1, 1, ('.format',)), ('Q', 'CQ.Q', 47, 1, 1, ('.format',)), ('Q', 'fq.<locals>.Q', 51, 1, 1, ('.format',))),
    'value': (3, 'V', 'X', True),
    'recursive': 'list[R] | None',
    'lambda': (3, 3),
    'before': "name 'not_yet' is not defined",
    'after': 5,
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
