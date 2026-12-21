"""A lambda's code reports its free variables, and the lambda its cells.

A lambda that closes over an enclosing function's names has those names in
``__code__.co_freevars``, sorted by code point, and one cell per name in
``__closure__``, holding the binding's current value.  Grail stamped
co_freevars and __closure__ only on a ``def``: every lambda answered ``()``
and ``None`` (#2822).

Each case checks the names and the cells' contents, and some call the
lambda, so a cell that reads a different binding from the body would show.
Cells are rebuilt per function object from its own context, so a second
activation has to report its own values; a lambda in a method of a
function-local class reads its enclosing function's names through the class
cell, whose reader the rebuild must not misread (it answered the method's
receiver).

Not covered: a generator expression's code (its generator has no gi_code
yet, the other half of #2822).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

gg = 'global'


def shape(f):
    cells = f.__closure__
    return (f.__code__.co_freevars,
            None if cells is None else tuple(c.cell_contents for c in cells))


def _results():
    out = {}

    def over_param(a):
        return lambda: a
    out['parameter'] = shape(over_param(1))
    out['parameter call'] = over_param(1)()

    def over_local():
        x = 1
        f = lambda: x
        x = 2
        return f
    out['local, rebound after'] = shape(over_local())
    out['local call'] = over_local()()

    out['nested lambda'] = shape((lambda a: lambda: a)(3))
    out['nested lambda, outer'] = shape(lambda a: lambda: a)

    def through_lambda(x):
        return lambda: lambda: x
    out['through a lambda, middle'] = shape(through_lambda(4))
    out['through a lambda, inner'] = shape(through_lambda(4)())

    out['global only'] = shape(lambda: gg)

    def shadowed(a):
        return lambda a: a
    out['own parameter shadows'] = shape(shadowed(1))

    def default_only(a):
        return lambda b=a: b
    out['default is not free'] = shape(default_only(5))

    def mixed_case():
        B = 1; a = 2; _c = 3; É = 4
        return lambda: (a, B, _c, É)
    out['code point order'] = shape(mixed_case())

    def in_listcomp():
        return [lambda: x for x in range(2)]
    out['listcomp variable'] = [shape(f) for f in in_listcomp()]
    out['listcomp calls'] = [f() for f in in_listcomp()]

    def in_genexp():
        return list(lambda: y for y in range(2))
    out['genexp variable'] = [shape(f)[0] for f in in_genexp()]
    out['genexp calls'] = [f() for f in in_genexp()]

    def outer_and_listcomp(k):
        return [lambda: (k, x) for x in range(1)]
    out['outer and listcomp'] = [shape(f)[0] for f in outer_and_listcomp(6)]

    class C:
        def m(self):
            return lambda: self
        z = 1
        f = lambda: z
    c = C()
    out['method self'] = (shape(c.m())[0], [v is c for v in shape(c.m())[1] or ()])
    out['class body'] = shape(C.f)

    def local_class():
        w = 7
        class D:
            def m(self):
                return lambda: w
        return D().m()
    out['through a local class'] = shape(local_class())
    out['through a local class call'] = local_class()()

    def declares_global():
        global gg
        return lambda: gg
    out['enclosing global'] = shape(declares_global())

    def declares_nonlocal():
        x = 8
        def g():
            nonlocal x
            return lambda: x
        return g()
    out['enclosing nonlocal'] = shape(declares_nonlocal())

    def write_cell():
        x = 1
        f = lambda: x
        for cell in f.__closure__ or ():
            cell.cell_contents = 9
        return f(), x
    out['write a cell'] = write_cell()

    out['second activation'] = (shape(over_param(10)), shape(over_param(20)))

    def reserved(self, nil):
        return lambda: (self, nil)
    out['Smalltalk-reserved names'] = shape(reserved(1, 2))
    out['Smalltalk-reserved names, again'] = shape(reserved(3, 4))

    def local_class_of(w):
        class D:
            def m(self):
                return lambda: w
        return D().m()
    out['through a local class, two calls'] = (shape(local_class_of(1)),
                                               shape(local_class_of(2)))

    def no_free():
        return lambda q: q + 1
    out['no free variables'] = shape(no_free())
    return out


EXPECTED = {
    'parameter': (('a',), (1,)),
    'parameter call': 1,
    'local, rebound after': (('x',), (2,)),
    'local call': 2,
    'nested lambda': (('a',), (3,)),
    'nested lambda, outer': ((), None),
    'through a lambda, middle': (('x',), (4,)),
    'through a lambda, inner': (('x',), (4,)),
    'global only': ((), None),
    'own parameter shadows': ((), None),
    'default is not free': ((), None),
    'code point order': (('B', '_c', 'a', 'É'), (1, 3, 2, 4)),
    'listcomp variable': [(('x',), (1,)), (('x',), (1,))],
    'listcomp calls': [1, 1],
    'genexp variable': [('y',), ('y',)],
    'genexp calls': [1, 1],
    'outer and listcomp': [('k', 'x')],
    'method self': (('self',), [True]),
    'class body': ((), None),
    'through a local class': (('w',), (7,)),
    'through a local class call': 7,
    'enclosing global': ((), None),
    'enclosing nonlocal': (('x',), (8,)),
    'write a cell': (9, 9),
    'second activation': ((('a',), (10,)), (('a',), (20,))),
    'Smalltalk-reserved names': (('nil', 'self'), (2, 1)),
    'Smalltalk-reserved names, again': (('nil', 'self'), (4, 3)),
    'through a local class, two calls': ((('w',), (1,)), (('w',), (2,))),
    'no free variables': ((), None),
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
