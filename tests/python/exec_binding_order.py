"""exec() adds names to its namespace in the order the source binds them (#3789)."""
import sys
import types

r = {}


def order(d):
    return ' '.join(k for k in d if k[:2] != '__')


def ran(src, **g):
    exec(src, g)
    return order(g)


r['assignments'] = ran('zeta = 1\nalpha = 2\nmid = 3\nbeta = 4\n')
r['every kind of binding'] = ran('''
import sys as z1, json as b1
from os import path as y1, sep as a1
def x1(q=1, *w): inner = q
class w1: attribute = 1
for v1, u1 in [(1, 2)]: t1 = v1
with open('/dev/null') as s1: r1 = 1
(q1 := 5)
p1 = o1 = [(n1 := k) for k in (1, 2)]
if 1: m1 = 1
else: e1 = 2
while 1:
    l1 = 1
    break
try: 1/0
except ZeroDivisionError as gone: k1 = 1
finally: j1 = 1
match [1, 2, 3]:
    case [i1, *h1]: pass
*g1, f1 = 1, 2
d1: int = 1
type c1 = int
''')
r['the value first'] = ran('b = (a := 1)\nd, c = (e := 2), 3\n')
r['a use is no binding'] = ran('try: late\nexcept NameError: first = 1\nlate = 2\n')
r['names already there stay put'] = ran('d = 4\nb = 5\na = 6\nc = 7\n', a=1, b=2)
r['many'] = ran(''.join('n%d = %d\n' % (i * 7919 % 300, i) for i in range(300))) == ' '.join(
    'n%d' % (i * 7919 % 300) for i in range(300))
r['a global a function binds'] = ran('def f():\n    global late, early\n    late = 1\n    early = 2\nz = 1\nf()\n')
r['reserved and underscore'] = ran('nil = 1\n_ = 2\nself = 3\nb = 4\n')


def again():
    g = {}
    exec('c = 1\nb = 2\n', g)
    exec('a = 1\nb = 3\nd = 4\nabc = 5\n', g)
    g['zz'] = 1
    exec('aa = 1\n', g)
    return order(g)


def while_it_runs():
    g = {}
    g['g'] = g
    exec('z = 1\ny = 2\nseen = [k for k in g if k[0] != "_"]\nb = 3\na = 4\n', g)
    return g['seen'], order(g)


def two_spaces():
    g, l = {'q': 1}, {}
    exec('z = 1\ny = 2\nq = 3\nb = 4\na = 5\nglobal t, s\ns = 1\nt = 2\n', g, l)
    return order(l), sorted(order(g).split())


def a_module():
    m = types.ModuleType('m')
    exec('z = 1\ny = 2\ndef b(): pass\na = 4\n', m.__dict__)
    return order(vars(m))


def in_a_function():
    exec('z = 1\ny = 2\nb = 3\na = 4\n')
    l = {}
    exec('z = 1\ny = 2\nb = 3\na = 4\n', None, l)
    return order(l)


def a_mapping():
    class Log(dict):
        def __setitem__(self, k, v):
            log.append(k)
            dict.__setitem__(self, k, v)
    log = []
    exec('z = 1\ny = 2\nb = 3\na = 4\n', {}, Log())
    return log


for f in again, while_it_runs, two_spaces, a_module, in_a_function, a_mapping:
    r[f.__name__.replace('_', ' ')] = f()


EXPECTED = {
    'assignments': 'zeta alpha mid beta',
    'every kind of binding': 'z1 b1 y1 a1 x1 w1 v1 u1 t1 s1 r1 q1 n1 p1 o1 m1 l1 k1 j1 i1 h1 g1 f1 d1 c1',
    'the value first': 'a b e d c',
    'a use is no binding': 'first late',
    'names already there stay put': 'a b d c',
    'many': True,
    'a global a function binds': 'f z late early',
    'reserved and underscore': 'nil _ self b',
    'again': 'c b a d abc zz aa',
    'while it runs': (['g', 'z', 'y'], 'g z y seen b a'),
    'two spaces': ('z y q b a', ['q', 's', 't']),
    'a module': 'z y b a',
    'in a function': 'z y b a',
    'a mapping': ['z', 'y', 'b', 'a'],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
