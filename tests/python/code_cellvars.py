"""code.co_cellvars: the names a function binds that a nested scope reads.

When a function nested in another reads one of its variables, the two
share the binding in a cell, and the outer function's code object lists
the name in ``co_cellvars``.  Grail's code objects had no such attribute
(#1698): ``f.__code__.co_cellvars`` was an AttributeError.

A nested scope here is a def, a lambda, a class body or a generator
expression, and a name read only by a deeper scope counts too, through the
scope between.  So is the annotate function CPython 3.14 compiles for a
def's or class's annotations: without ``from __future__ import
annotations``, ``def g(a: outer)`` in bar makes outer one of bar's cells.
A local variable's annotation is never evaluated, so a name it reads
directly is not a cell, though one read by a lambda or comprehension inside
it is.  Under the future import no annotation makes a cell.  A name the nested scope binds itself, or declares global,
does not; one it declares nonlocal does.  CPython lists the cells that are
parameters first, in parameter order, then the rest sorted by code point.

Not checked:
- a lambda in a list comprehension that reads the comprehension's own
  variable (``[lambda: y for y in z]``).  CPython inlines the comprehension
  (PEP 709), so y is a cell of the enclosing function; Grail gives the
  comprehension's variables no place in the function and answers ().
- co_varnames, co_nlocals and co_names, the rest of #1698.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

FUTURE = 'from __future__ import annotations\n'

ANNOTATED = {
    'local plain': '    inner: outer = 1\n',
    'local lambda': '    inner: (lambda: outer) = 1\n',
    'local generator': '    inner: (outer for y in z) = 1\n',
    'local list comprehension': '    inner: [outer for y in z] = 1\n',
    'parameter': '    def g(a: outer): pass\n',
    'return': '    def g() -> outer: pass\n',
    'parameter list comprehension': '    def g(a: [outer for y in z]): pass\n',
    'parameter generator': '    def g(a: (outer for y in z)): pass\n',
    'parameter lambda': '    def g(a: (lambda: outer)): pass\n',
    'class body': '    class C:\n        v: outer\n',
    'class body list comprehension': '    class C:\n        v: [outer for y in z]\n',
}


def cells(f):
    return f.__code__.co_cellvars


def annotated(future, body):
    ns = {}
    exec(future + 'def bar():\n    outer = 1\n    z = ()\n' + body + '    return 1\n', ns)
    return cells(ns['bar'])


def _results():
    out = {}

    def no_nested(a, b):
        c = a + b
        return c
    out['no nested scope'] = cells(no_nested)

    def params_and_local(b, a):
        c = 1
        def g(): return a, b, c
        return g
    out['parameters first'] = cells(params_and_local)

    def order(zz, aa):
        yy = 1; bb = 2
        def g(): return bb, yy, zz
        return g
    out['then sorted'] = cells(order)

    def code_point(Q):
        a = 1; Z = 2; _b = 3; B = 4
        def g(): return a, Z, _b, B, Q
        return g
    out['code point order'] = cells(code_point)

    def only_read_locally():
        x = 1
        def g(): return 2
        return x, g
    out['nested scope reads nothing'] = cells(only_read_locally)

    def through_middle():
        x = 1
        def g():
            def h(): return x
            return h
        return g
    out['read by a deeper scope'] = cells(through_middle)
    out['the scope between'] = cells(through_middle())

    def nonlocal_write():
        x = 1
        def g():
            nonlocal x
            x = 2
        return g
    out['nonlocal'] = cells(nonlocal_write)

    def global_in_child():
        x = 1
        def g():
            global x
            return x
        return g
    out['global in nested scope'] = cells(global_in_child)

    def shadowed(a):
        def g(a): return a
        return g
    out['shadowed by a parameter'] = cells(shadowed)

    def rebound_inside(a):
        def g():
            a = 2
            return a
        return g
    out['bound in nested scope'] = cells(rebound_inside)

    def unused_child():
        x = 1
        def g(): return x
        del g
    out['nested def never called'] = cells(unused_child)

    def class_body():
        x = 1
        class C:
            y = x
        return C
    out['class body'] = cells(class_body)

    def method_in_class():
        x = 1
        class C:
            def m(self): return x
        return C
    out['method of a local class'] = cells(method_in_class)

    def lambda_reads(k):
        return lambda: k
    out['lambda'] = cells(lambda_reads)

    lam = lambda a: (lambda: a)
    out['lambda of a lambda'] = cells(lam)
    out['inner lambda'] = cells(lam(1))

    def lambda_in_listcomp():
        x = 1
        return [lambda: x for _ in 'a']
    out['lambda in list comprehension'] = cells(lambda_in_listcomp)

    def listcomp_only(k, xs):
        return [x * k for x in xs]
    out['list comprehension'] = cells(listcomp_only)

    def genexp_arg(k, xs):
        return sum(x * k for x in xs)
    out['generator expression argument'] = cells(genexp_arg)

    def genexp_paren(xs):
        k = 2
        return list((x, k) for x in xs if x > k)
    out['generator expression'] = cells(genexp_paren)

    def genexp_later_iter(xs, ys):
        return (x for x in xs for y in ys)
    out['generator later iterable'] = cells(genexp_later_iter)

    def genexp_first_iter(xs):
        return (x for x in xs)
    out['generator first iterable'] = cells(genexp_first_iter)

    def genexp_rebinds(x):
        return (x for x in x)
    out['generator binds the name'] = cells(genexp_rebinds)

    def comp_in_genexp(xs, k):
        return ([y * k for y in x] for x in xs)
    out['comprehension in generator'] = cells(comp_in_genexp)

    def lambda_in_genexp(xs, k):
        return (lambda: k for x in xs)
    out['lambda in generator'] = cells(lambda_in_genexp)

    def lambda_default_in_genexp(xs, k):
        return (lambda a=k: a for x in xs)
    out['lambda default in generator'] = cells(lambda_default_in_genexp)

    def default_only(k):
        def g(a=k): return a
        return g
    out['default of a nested def'] = cells(default_only)

    def decorator_only(deco):
        @deco
        def g(): pass
        return g
    out['decorator of a nested def'] = cells(decorator_only)

    def local_annotation(x):
        a: x
        return x
    out['local annotation'] = cells(local_annotation)

    class K:
        def m(self): return __class__
        def n(self): return super().__init__
    out['method using __class__'] = cells(K.m)
    out['method using super()'] = cells(K.n)

    out['module code'] = compile('x = 1\ndef f(): return x\n', '<s>', 'exec').co_cellvars
    out['class body code'] = compile('class C:\n    y = 1\n', '<s>', 'exec').co_cellvars

    for prefix, future in (('annotation ', ''), ('future annotation ', FUTURE)):
        for name, body in ANNOTATED.items():
            out[prefix + name] = annotated(future, body)
    return out


EXPECTED = {
    'no nested scope': (),
    'parameters first': ('b', 'a', 'c'),
    'then sorted': ('zz', 'bb', 'yy'),
    'code point order': ('Q', 'B', 'Z', '_b', 'a'),
    'nested scope reads nothing': (),
    'read by a deeper scope': ('x',),
    'the scope between': (),
    'nonlocal': ('x',),
    'global in nested scope': (),
    'shadowed by a parameter': (),
    'bound in nested scope': (),
    'nested def never called': ('x',),
    'class body': ('x',),
    'method of a local class': ('x',),
    'lambda': ('k',),
    'lambda of a lambda': ('a',),
    'inner lambda': (),
    'lambda in list comprehension': ('x',),
    'list comprehension': (),
    'generator expression argument': ('k',),
    'generator expression': ('k',),
    'generator later iterable': ('ys',),
    'generator first iterable': (),
    'generator binds the name': (),
    'comprehension in generator': ('k',),
    'lambda in generator': ('k',),
    'lambda default in generator': ('k',),
    'default of a nested def': (),
    'decorator of a nested def': (),
    'local annotation': (),
    'method using __class__': (),
    'method using super()': (),
    'module code': (),
    'class body code': (),
    'annotation local plain': (),
    'annotation local lambda': ('outer',),
    'annotation local generator': ('outer',),
    'annotation local list comprehension': ('outer',),
    'annotation parameter': ('outer',),
    'annotation return': ('outer',),
    'annotation parameter list comprehension': ('outer', 'z'),
    'annotation parameter generator': ('outer', 'z'),
    'annotation parameter lambda': ('outer',),
    'annotation class body': ('outer',),
    'annotation class body list comprehension': ('outer', 'z'),
    'future annotation local plain': (),
    'future annotation local lambda': (),
    'future annotation local generator': (),
    'future annotation local list comprehension': (),
    'future annotation parameter': (),
    'future annotation return': (),
    'future annotation parameter list comprehension': (),
    'future annotation parameter generator': (),
    'future annotation parameter lambda': (),
    'future annotation class body': (),
    'future annotation class body list comprehension': (),
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
