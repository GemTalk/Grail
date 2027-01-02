"""``co_names`` of the code compile() returns.

CPython lists there every name the code of a compiled source takes by name, in
the order its compiler meets them, with the ones it adds itself: a docstring's
``__doc__`` and what an annotation needs.  Grail answered the empty tuple for
any source, which stops numexpr: it compiles an expression and reads
``co_names`` to learn the variables (#4148).

Each row is a source in one of compile()'s modes.
"""

import sys
import warnings

r = {}


def names(key, source, mode='exec', **kw):
    try:
        r[key] = compile(source, 'f', mode, **kw).co_names
    except Exception as e:
        r[key] = '%s: %s' % (type(e).__name__, e)


EVAL = [
    'a', '1', 'a+b*2', 'a.b.c', 'a.b + a', 'f(x, *y, k=z, **w)', 'a if b else c',
    'a and b or not c', 'a < b <= c', 'x[i:j, k]', 'x[i].y(z)', '(a, [b], {c}, {d: e, **g})',
    '[i for i in y if k]', '[i*j for i in a for j in i.b if c]', '{i: j for i, j in z}',
    '[(i, [i for i in j]) for i in k]', '(i for i in y if k)', 'list(i for i in y)',
    '[lambda: i for i in y]', 'lambda a, b=c, *, d=e: a.q + z', '(y := x, y)',
    '[(q := i) for i in y]', 'True is None or False', '__debug__', '"doc"', "'a' 'b'",
    'f"{x!r:>{w}}"', 'f"a{x}b{y.z}{f(q):d}"', 'f"{x=}"', 't"{x} {y:{w}}"', 'super().x',
    'super(A, b).c', 'print(print)', '-a ** ~b', 'a @ b', 'sin(a) + 3*cos(b) / where(c, d, e)',
    'all(x for x in y)', '_ + _', '(yield_ for yield_ in _)', 'été + naïve',
]
for source in EVAL:
    names('eval: ' + source, source, 'eval')

EXEC = [
    '', 'pass', 'x = 1', 'x = y = z', 'a, (b, *c) = d', 'a.b = c', 'a[b] = c', 'a += b',
    'a.b += c', 'a[b] += c', 'del a, b.c, d[e]', 'global g\ng = 1', 'a; b; a',
    'if 0: qq', 'if a: b\nelif c: d\nelse: e', 'while a: b\nelse: c',
    'for i in r: print(i)', 'for a.b, c in d: break\nelse: e',
    'with a as b, c() as d.e: f', 'with a: b', 'try: a\nexcept B: c\nelse: d\nfinally: e',
    'try: a\nexcept (B, C) as e: f(e)', 'try: a\nexcept* B as e: c', 'try: a\nfinally: b',
    'raise A from b', 'raise', 'assert a, b', 'if __debug__: a',
    'import a', 'import a.b.c', 'import a.b as c, d.e', 'from a.b import c as d, e',
    'from a import *', 'from . import q', 'from ..p import q', 'from __future__ import division',
    'def f(a, b=c, *d, e=g, **h): return a.i + j', '@d\n@e.f\ndef g(x: T) -> U: pass',
    'async def f(): await x', 'def f[T](a: T = d): pass', '@d\nclass C(B, k=v):\n  a = b',
    '@d\nclass C[T](B, k=v):\n  a = b', 'type X = Y', 'type X[T] = T', 'class C: pass\nC().x',
    'match x:\n case P(a=b): pass', 'match x:\n case [a, P(), *c] as d if e: f',
    'match x:\n case {k.v: a, **r}: a\n case u.v | 3: b\n case _: c',
    'match x:\n case (P(a) | Q(a)) as b: pass', '_ = 1\nprint(_)',
    '"doc"', '"doc"\nx = 1', 'x = 1\n"not doc"', 'f"not doc"', 'b"not doc"',
    'x: int = 1', 'x: int', '(x): int = y', '(x): int', 'a.b: c = d', 'a.b: c', 'a[b]: c',
    '"doc"\nx: int = 1\ny = z', 'if a:\n x: int = 1\nelse:\n y: b', 'def f():\n x: int = 1',
    'class C:\n x: int = 1', 'for i in a: i: int\nj = 1',
    'from __future__ import annotations\nx: int = 1\ny: foo',
    'from __future__ import annotations\n(x): int = 1\na.b: c',
    '"doc"\nfrom __future__ import annotations\nx: int',
    'x: int\n__annotate__\n__conditional_annotations__', '__doc__ = 1',
    'def f():\n  def g(): return h\n  return g\nf()()', 'x = [i for i in y]; i',
    'x = lambda: y', 'print("\\\\d")', 'try:\n  x\nexcept E:\n  raise\nz',
    'a = b if c else d; e', 'exec("a")', 'a: b = c; d: e = f',
    'class A:\n  def m(self): return super().n\nA.m', 'x\r\ny\r\n', '# only\n', 'a\\\n.b',
]
for source in EXEC:
    names('exec: ' + source, source)

for source in ['a', '"doc"', 'a.b = c', 'x: int = 1', 'for i in y: i\n', '"doc"; a']:
    names('single: ' + source, source, 'single')

for level in (0, 1, 2):
    for source in ['"doc"\na', 'assert a, b\nc', 'if __debug__: a\nb']:
        names('optimize %d: %s' % (level, source), source, optimize=level)

names('bytes', b'# coding: latin-1\nx = y.\xe9\n')
names('marked', b'\xef\xbb\xbfa + b', 'eval')

# The same answer each time, and after a change of another field.
code = compile('a + b.c', 'f', 'eval')
r['twice'] = code.co_names == code.co_names == ('a', 'b', 'c')
r['replaced'] = compile('a + b.c', 'f', 'eval').replace(co_filename='g').co_names
r['replaced after'] = code.replace(co_filename='g').co_names
r['replaced, optimized'] = compile('"doc"\nassert a\nb', 'f', 'exec', optimize=2).replace(
    co_filename='g').co_names

# Reading the names compiles nothing, so it does not warn a second time.
with warnings.catch_warnings(record=True) as seen:
    warnings.simplefilter('always')
    code = compile("a = '\\d'; b = 1if c else 2", 'f', 'exec')
    compiled = len(seen)
    r['warning names'] = code.co_names
    r['warnings'] = (compiled, len(seen))
with warnings.catch_warnings():
    warnings.simplefilter('ignore')
    code = compile("a = '\\d'", 'f', 'exec')
with warnings.catch_warnings():
    warnings.simplefilter('error')
    r['a warning that would raise'] = code.co_names

# What numexpr does with an expression.
namespace = {'a': 3, 'b': 4}
code = compile('2*a + b', '<expr>', 'eval')
r['numexpr'] = eval(code, {name: namespace[name] for name in code.co_names})
# The code of a tree, too.
import ast
r['from a tree'] = compile(ast.parse('q = a.b + c'), 'f', 'exec').co_names
r['from an eval tree'] = compile(ast.parse('a + b', mode='eval'), 'f', 'eval').co_names


# A function's co_names leave __debug__ out as well.
def debugging():
    return __debug__ and spam


r['in a function'] = debugging.__code__.co_names

EXPECTED = {
    'eval: a': ('a',),
    'eval: 1': (),
    'eval: a+b*2': ('a', 'b'),
    'eval: a.b.c': ('a', 'b', 'c'),
    'eval: a.b + a': ('a', 'b'),
    'eval: f(x, *y, k=z, **w)': ('f', 'x', 'y', 'z', 'w'),
    'eval: a if b else c': ('b', 'a', 'c'),
    'eval: a and b or not c': ('a', 'b', 'c'),
    'eval: a < b <= c': ('a', 'b', 'c'),
    'eval: x[i:j, k]': ('x', 'i', 'j', 'k'),
    'eval: x[i].y(z)': ('x', 'i', 'y', 'z'),
    'eval: (a, [b], {c}, {d: e, **g})': ('a', 'b', 'c', 'd', 'e', 'g'),
    'eval: [i for i in y if k]': ('y', 'k'),
    'eval: [i*j for i in a for j in i.b if c]': ('a', 'b', 'c'),
    'eval: {i: j for i, j in z}': ('z',),
    'eval: [(i, [i for i in j]) for i in k]': ('k', 'j'),
    'eval: (i for i in y if k)': ('y',),
    'eval: list(i for i in y)': ('list', 'y'),
    'eval: [lambda: i for i in y]': ('y',),
    'eval: lambda a, b=c, *, d=e: a.q + z': ('c', 'e'),
    'eval: (y := x, y)': ('x', 'y'),
    'eval: [(q := i) for i in y]': ('y', 'q'),
    'eval: True is None or False': (),
    'eval: __debug__': (),
    'eval: "doc"': (),
    "eval: 'a' 'b'": (),
    'eval: f"{x!r:>{w}}"': ('x', 'w'),
    'eval: f"a{x}b{y.z}{f(q):d}"': ('x', 'y', 'z', 'f', 'q'),
    'eval: f"{x=}"': ('x',),
    'eval: t"{x} {y:{w}}"': ('x', 'y', 'w'),
    'eval: super().x': ('super', 'x'),
    'eval: super(A, b).c': ('super', 'A', 'b', 'c'),
    'eval: print(print)': ('print',),
    'eval: -a ** ~b': ('a', 'b'),
    'eval: a @ b': ('a', 'b'),
    'eval: sin(a) + 3*cos(b) / where(c, d, e)': ('sin', 'a', 'cos', 'b', 'where', 'c', 'd', 'e'),
    'eval: all(x for x in y)': ('all', 'y'),
    'eval: _ + _': ('_',),
    'eval: (yield_ for yield_ in _)': ('_',),
    'eval: été + naïve': ('été', 'naïve'),
    'exec: ': (),
    'exec: pass': (),
    'exec: x = 1': ('x',),
    'exec: x = y = z': ('z', 'x', 'y'),
    'exec: a, (b, *c) = d': ('d', 'a', 'b', 'c'),
    'exec: a.b = c': ('c', 'a', 'b'),
    'exec: a[b] = c': ('c', 'a', 'b'),
    'exec: a += b': ('a', 'b'),
    'exec: a.b += c': ('a', 'b', 'c'),
    'exec: a[b] += c': ('a', 'b', 'c'),
    'exec: del a, b.c, d[e]': ('a', 'b', 'c', 'd', 'e'),
    'exec: global g\ng = 1': ('g',),
    'exec: a; b; a': ('a', 'b'),
    'exec: if 0: qq': ('qq',),
    'exec: if a: b\nelif c: d\nelse: e': ('a', 'b', 'c', 'd', 'e'),
    'exec: while a: b\nelse: c': ('a', 'b', 'c'),
    'exec: for i in r: print(i)': ('r', 'i', 'print'),
    'exec: for a.b, c in d: break\nelse: e': ('d', 'a', 'b', 'c', 'e'),
    'exec: with a as b, c() as d.e: f': ('a', 'b', 'c', 'd', 'e', 'f'),
    'exec: with a: b': ('a', 'b'),
    'exec: try: a\nexcept B: c\nelse: d\nfinally: e': ('a', 'd', 'B', 'c', 'e'),
    'exec: try: a\nexcept (B, C) as e: f(e)': ('a', 'B', 'C', 'e', 'f'),
    'exec: try: a\nexcept* B as e: c': ('a', 'B', 'e', 'c'),
    'exec: try: a\nfinally: b': ('a', 'b'),
    'exec: raise A from b': ('A', 'b'),
    'exec: raise': (),
    'exec: assert a, b': ('a', 'b'),
    'exec: if __debug__: a': ('a',),
    'exec: import a': ('a',),
    'exec: import a.b.c': ('a.b.c', 'a'),
    'exec: import a.b as c, d.e': ('a.b', 'b', 'c', 'd.e', 'd'),
    'exec: from a.b import c as d, e': ('a.b', 'c', 'd', 'e'),
    'exec: from a import *': ('a',),
    'exec: from . import q': ('', 'q'),
    'exec: from ..p import q': ('p', 'q'),
    'exec: from __future__ import division': ('__future__', 'division'),
    'exec: def f(a, b=c, *d, e=g, **h): return a.i + j': ('c', 'g', 'f'),
    'exec: @d\n@e.f\ndef g(x: T) -> U: pass': ('d', 'e', 'f', 'g'),
    'exec: async def f(): await x': ('f',),
    'exec: def f[T](a: T = d): pass': ('d', 'f'),
    'exec: @d\nclass C(B, k=v):\n  a = b': ('d', 'B', 'v', 'C'),
    'exec: @d\nclass C[T](B, k=v):\n  a = b': ('d', 'C'),
    'exec: type X = Y': ('X',),
    'exec: type X[T] = T': ('X',),
    'exec: class C: pass\nC().x': ('C', 'x'),
    'exec: match x:\n case P(a=b): pass': ('x', 'P', 'b'),
    'exec: match x:\n case [a, P(), *c] as d if e: f': ('x', 'P', 'a', 'c', 'd', 'e', 'f'),
    'exec: match x:\n case {k.v: a, **r}: a\n case u.v | 3: b\n case _: c': ('x', 'k', 'v', 'a', 'r', 'u', 'b', 'c'),
    'exec: match x:\n case (P(a) | Q(a)) as b: pass': ('x', 'P', 'Q', 'a', 'b'),
    'exec: _ = 1\nprint(_)': ('_', 'print'),
    'exec: "doc"': ('__doc__',),
    'exec: "doc"\nx = 1': ('__doc__', 'x'),
    'exec: x = 1\n"not doc"': ('x',),
    'exec: f"not doc"': (),
    'exec: b"not doc"': (),
    'exec: x: int = 1': ('__conditional_annotations__', 'x', '__annotate__'),
    'exec: x: int': ('__conditional_annotations__', '__annotate__'),
    'exec: (x): int = y': ('__conditional_annotations__', 'y', 'x'),
    'exec: (x): int': ('__conditional_annotations__',),
    'exec: a.b: c = d': ('__conditional_annotations__', 'd', 'a', 'b'),
    'exec: a.b: c': ('__conditional_annotations__', 'a'),
    'exec: a[b]: c': ('__conditional_annotations__', 'a', 'b'),
    'exec: "doc"\nx: int = 1\ny = z': ('__conditional_annotations__', '__doc__', 'x', 'z', 'y', '__annotate__'),
    'exec: if a:\n x: int = 1\nelse:\n y: b': ('__conditional_annotations__', 'a', 'x', '__annotate__'),
    'exec: def f():\n x: int = 1': ('f',),
    'exec: class C:\n x: int = 1': ('C',),
    'exec: for i in a: i: int\nj = 1': ('__conditional_annotations__', 'a', 'i', 'j', '__annotate__'),
    'exec: from __future__ import annotations\nx: int = 1\ny: foo': ('__conditional_annotations__', '__future__', 'annotations', 'x', '__annotations__'),
    'exec: from __future__ import annotations\n(x): int = 1\na.b: c': ('__conditional_annotations__', '__future__', 'annotations', 'x', 'a'),
    'exec: "doc"\nfrom __future__ import annotations\nx: int': ('__conditional_annotations__', '__doc__', '__future__', 'annotations', '__annotations__'),
    'exec: x: int\n__annotate__\n__conditional_annotations__': ('__conditional_annotations__', '__annotate__'),
    'exec: __doc__ = 1': ('__doc__',),
    'exec: def f():\n  def g(): return h\n  return g\nf()()': ('f',),
    'exec: x = [i for i in y]; i': ('y', 'x', 'i'),
    'exec: x = lambda: y': ('x',),
    'exec: print("\\\\d")': ('print',),
    'exec: try:\n  x\nexcept E:\n  raise\nz': ('x', 'E', 'z'),
    'exec: a = b if c else d; e': ('c', 'b', 'd', 'a', 'e'),
    'exec: exec("a")': ('exec',),
    'exec: a: b = c; d: e = f': ('__conditional_annotations__', 'c', 'a', 'f', 'd', '__annotate__'),
    'exec: class A:\n  def m(self): return super().n\nA.m': ('A', 'm'),
    'exec: x\r\ny\r\n': ('x', 'y'),
    'exec: # only\n': (),
    'exec: a\\\n.b': ('a', 'b'),
    'single: a': ('a',),
    'single: "doc"': (),
    'single: a.b = c': ('c', 'a', 'b'),
    'single: x: int = 1': ('__conditional_annotations__', 'x', '__annotate__'),
    'single: for i in y: i\n': ('y', 'i'),
    'single: "doc"; a': ('a',),
    'optimize 0: "doc"\na': ('__doc__', 'a'),
    'optimize 0: assert a, b\nc': ('a', 'b', 'c'),
    'optimize 0: if __debug__: a\nb': ('a', 'b'),
    'optimize 1: "doc"\na': ('__doc__', 'a'),
    'optimize 1: assert a, b\nc': ('c',),
    'optimize 1: if __debug__: a\nb': ('a', 'b'),
    'optimize 2: "doc"\na': ('a',),
    'optimize 2: assert a, b\nc': ('c',),
    'optimize 2: if __debug__: a\nb': ('a', 'b'),
    'bytes': ('y', 'é', 'x'),
    'marked': ('a', 'b'),
    'twice': True,
    'replaced': ('a', 'b', 'c'),
    'replaced after': ('a', 'b', 'c'),
    'replaced, optimized': ('b',),
    'warning names': ('a', 'c', 'b'),
    'warnings': (2, 2),
    'a warning that would raise': ('a',),
    'numexpr': 10,
    'from a tree': ('a', 'b', 'c', 'q'),
    'from an eval tree': ('a', 'b'),
    'in a function': ('spam',),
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
