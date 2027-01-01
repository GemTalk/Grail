"""A comprehension's target that a closure captures is a cell of the function.

CPython inlines a list, set or dict comprehension into the function around it
(PEP 709).  Its targets are then that function's fast locals, and one that a
lambda or a generator expression inside the comprehension reads is a cell as
well: ``def f(r): return [lambda: x for x in r]`` has ``co_cellvars ('x',)``
and ``co_varnames ('r', 'x')``.  Grail's co_cellvars left it out (#2881).

Cells that are fast locals too come first, in co_varnames' order, and the
others after them, sorted.
"""

import sys
import types

r = {}

SOURCE = '''
def f1(r): return [lambda: x for x in r]
def f2(r): return [y for x in r for y in (lambda: x)()]
def f3(r): return {x: (lambda: x+k) for x,k in r}
def f4(r):
    x = 0; g = lambda: x
    return [x for x in r]
def f5(x): return [lambda: x for x in x]
def f6(r):
    global x
    x = 1
    return [lambda: x for x in r]
def f7(r): return [[lambda: (x,y) for y in x] for x in r]
def f8(r): return [(i for i in range(x)) for x in r]
def f9(r): return [(i for i in r if x) for x in r]
def g1(r):
    b = 1; a = 2
    def h(): return a, b
    return [lambda: z for z in r]
def g2(r): return ((lambda: x) for x in r)
def g3(r): return ([lambda: y for y in x] for x in r)
l1 = lambda r: [lambda: x for x in r]
l2 = lambda r: [x for x in r]
def g4(r): return [lambda: [x for _ in r] for x in r]
def g5(r): return [lambda x: x for x in r]
def g6(r):
    return [q for x in r if (q := (lambda: x)())]
def g7(r):
    return [lambda: q for x in r if (q := x)]
def g8(r):
    class C:
        v = [lambda: x for x in r]
    return C
class K:
    v = [lambda: x for x in (1,2)]
def g9(r): return [lambda: _ for _ in r]
def h1(r):
    return [x for x in r], (lambda: x)
def h2(r):
    return [lambda: x for x in r], x
def h3(r):
    x = 1
    return [lambda: x for x in r], x
def h4(r):
    def k():
        nonlocal x
        return [lambda: x for x in r]
    x = 1
    return k
def h5(r):
    return [{x for _ in y} for x, y in r for w in (lambda: y)()]
async def h6(r): return [lambda: x async for x in r]
def h7(r): return [lambda: a.b for a.b in r]
def h8(r): return [lambda: x for x, *y in r if (lambda: y)]

def i1(r, a): return {lambda: (x, a): 1 for x in r}
def i2(r): return {(lambda: (b, a)) for b, a in r for c in b}
def i3(r):
    z = 1
    def g(): return z
    return [lambda: (w, k) for w, k in r], [lambda: a for a in r], [q for q in r]
def i4(r): return [[x for x in y] for y in r if (lambda: y)], [lambda: x for x in r]
def i5(r): return ([x for x in y] + [lambda: y] for y in r)
def i6(r): return (([x for x in y], lambda: x) for y in r)
def i7(r, d=[lambda: x for x in (1,)]): return d
def i8(r): return lambda s: [lambda: (s, t, r) for t in s]
def i9(r):
    for v in [lambda: u for u in r]:
        try: pass
        except E as e: return [lambda: (e, n) for n in v]
'''


def functions():
    ns = {'E': ValueError, 'a': None}
    for part in SOURCE.split('\ndef ')[1:]:
        part = part.split('\nclass ')[0].split('\nl1 ')[0].split('\nasync ')[0]
        exec('def ' + part, ns)
    for part in SOURCE.split('\nasync def ')[1:]:
        exec('async def ' + part.split('\ndef ')[0], ns)
    for line in SOURCE.split('\n'):
        if line.startswith('l') and ' = lambda' in line:
            exec(line, ns)
    return ns


names = functions()
for name, f in names.items():
    if isinstance(f, types.FunctionType):
        code = f.__code__
        r[name] = (code.co_cellvars, code.co_varnames, code.co_freevars)


def record(key, code):
    r[key] = (code.co_cellvars, code.co_varnames, code.co_freevars)


# The code objects reached by calling.
rows = [(1, 2), (3, 4)]
for name in ('f1', 'f4', 'f6', 'g5', 'g9', 'h2', 'h3'):
    for i, each in enumerate(names[name](rows) if name != 'h2' else []):
        if callable(each):
            record('%s result %d' % (name, i), each.__code__)
for name in ('g2', 'g3', 'i5', 'i6'):
    record(name + ' generator', names[name]([[1], [2]]).gi_code)
record('i8 result', names['i8'](1).__code__)
r['f1 values'] = [g() for g in names['f1']('abc')]
r['g1 values'] = [g() for g in names['g1']('abc')]
r['f3 values'] = [g() for g in names['f3'](rows).values()]
r['i3 values'] = [g() for g in names['i3'](rows)[0]]

EXPECTED = {
    'f1': (('x',), ('r', 'x'), ()),
    'f2': (('x',), ('r', 'x', 'y'), ()),
    'f3': (('x', 'k'), ('r', 'x', 'k'), ()),
    'f4': (('x',), ('r', 'g', 'x'), ()),
    'f5': (('x',), ('x',), ()),
    'f6': (('x',), ('r', 'x'), ()),
    'f7': (('x', 'y'), ('r', 'x', 'y'), ()),
    'f8': ((), ('r', 'x'), ()),
    'f9': (('x',), ('r', 'x'), ()),
    'g1': (('z', 'a', 'b'), ('r', 'h', 'z'), ()),
    'g2': ((), ('r',), ()),
    'g3': ((), ('r',), ()),
    'g4': (('r', 'x'), ('r', 'x'), ()),
    'g5': ((), ('r', 'x'), ()),
    'g6': (('x',), ('r', 'x', 'q'), ()),
    'g7': (('q',), ('r', 'x'), ()),
    'g8': (('r',), ('r', 'C'), ()),
    'g9': (('_',), ('r', '_'), ()),
    'h1': ((), ('r', 'x'), ()),
    'h2': (('x',), ('r', 'x'), ()),
    'h3': (('x',), ('r', 'x'), ()),
    'h4': (('r', 'x'), ('r', 'k'), ()),
    'h5': (('y',), ('r', 'x', 'y', 'w', '_'), ()),
    'h7': ((), ('r',), ()),
    'h8': (('x', 'y'), ('r', 'x', 'y'), ()),
    'i1': (('a', 'x'), ('r', 'a', 'x'), ()),
    'i2': (('b', 'a'), ('r', 'b', 'a', 'c'), ()),
    'i3': (('w', 'k', 'a', 'z'), ('r', 'g', 'w', 'k', 'a', 'q'), ()),
    'i4': (('y', 'x'), ('r', 'y', 'x'), ()),
    'i5': ((), ('r',), ()),
    'i6': ((), ('r',), ()),
    'i7': ((), ('r', 'd'), ()),
    'i8': (('r',), ('r',), ()),
    'i9': (('u', 'n', 'e'), ('r', 'u', 'v', 'n'), ()),
    'h6': (('x',), ('r', 'x'), ()),
    'l1': (('x',), ('r', 'x'), ()),
    'l2': ((), ('r', 'x'), ()),
    'f1 result 0': ((), (), ('x',)),
    'f1 result 1': ((), (), ('x',)),
    'f6 result 0': ((), (), ('x',)),
    'f6 result 1': ((), (), ('x',)),
    'g5 result 0': ((), ('x',), ()),
    'g5 result 1': ((), ('x',), ()),
    'g9 result 0': ((), (), ('_',)),
    'g9 result 1': ((), (), ('_',)),
    'g2 generator': (('x',), ('.0',), ()),
    'g3 generator': (('y',), ('.0', 'x', 'y'), ()),
    'i5 generator': (('y',), ('.0', 'x'), ()),
    'i6 generator': ((), ('.0', 'y', 'x'), ()),
    'i8 result': (('s', 't'), ('s', 't'), ('r',)),
    'f1 values': ['c', 'c', 'c'],
    'g1 values': ['c', 'c', 'c'],
    'f3 values': [7, 7],
    'i3 values': [(3, 4), (3, 4)],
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
