"""A generator expression's generator has CPython's ``<genexpr>`` code object.

``gi_code`` (``ag_code`` for an async one) answers a code object named
``<genexpr>`` with the expression's qualified name, one positional parameter
-- the outermost iterator, which CPython evaluates outside and passes in as
``.0`` -- and the flags, local names, free variables and cell variables
CPython gives it.  Grail's generator had no gi_code at all (#2822).

The cases follow the scoping rules the names come from: a comprehension's
first iterable runs outside its scope, a list comprehension inlined in it
gives it its targets (PEP 709), a walrus target binds in the enclosing
function, a ``global`` declaration makes a name no free variable, a lambda
that captures a target makes it a cell, and the wildcard ``_`` is spelled
``_``.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

gg = 'global'


def code(g):
    return g.ag_code if hasattr(g, 'ag_code') else g.gi_code


def shape(g):
    c = code(g)
    return (c.co_name, c.co_qualname, hex(c.co_flags), c.co_argcount,
            c.co_posonlyargcount, c.co_kwonlyargcount, c.co_varnames,
            c.co_freevars, c.co_cellvars)


MODULE_LEVEL = (x for x in [1])


class AtModule:
    g = (x for x in [1])


def _results():
    out = {}
    out['module level'] = shape(MODULE_LEVEL)
    out['module-level class body'] = shape(AtModule.g)

    def over_param(k):
        return (x * k for x in [1])
    out['free parameter'] = shape(over_param(2))

    def tuple_targets():
        return ((a, b) for a, b in [(1, 2)] if a for c in [3])
    out['tuple targets, two clauses'] = shape(tuple_targets())

    def captured():
        return ((lambda: x) for x in [1])
    out['target captured by a lambda'] = shape(captured())

    def two_levels(k):
        return ((x * y for y in [1]) for x in [k])
    g = two_levels(1)
    out['outer of two'] = shape(g)
    out['inner of two'] = shape(next(g))

    def first_iterable(k):
        return (k for x in (y for y in [k]))
    out['first iterable runs outside'] = shape(first_iterable(1))

    def inner_first_iterable(k):
        return (list(k for k in k) for x in [1])
    out['inner first iterable runs here'] = shape(inner_first_iterable([1]))

    def inlined():
        return (x for x in [1] if [y for y in [x]])
    out['inlined listcomp target'] = shape(inlined())

    def inlined_captured():
        return (x for x in [1] if [lambda: y for y in [x]])
    out['inlined target captured'] = shape(inlined_captured())

    def walrus(k):
        return ((y := x) for x in [k])
    out['walrus target is free'] = shape(walrus(1))

    def declared_global(k):
        global gg
        return (gg for x in [k])
    out['declared global'] = shape(declared_global(1))

    class K:
        def m(self):
            return (self for x in [1])
    out['method self'] = shape(K().m())

    def local_class():
        class L:
            g = (x for x in [1])
        return L.g
    out['function-local class body'] = shape(local_class())

    in_lambda = lambda q: (q for x in [1])
    out['in a lambda'] = shape(in_lambda(1))

    def wildcard():
        return ((_ for _ in [1]) for _ in [2])
    out['wildcard target'] = shape(wildcard())

    def wildcard_free():
        _ = 1
        return (_ for x in [1])
    out['wildcard free'] = shape(wildcard_free())

    def wildcard_cell():
        return ((lambda: _) for _ in [1])
    out['wildcard cell'] = shape(wildcard_cell())

    def code_point_order(B, a, _c):
        return (B + a + _c for x in [1])
    out['code point order'] = shape(code_point_order(1, 2, 3))

    async def agen():
        yield 1

    def async_genexp():
        return (x async for x in agen())
    out['async'] = shape(async_genexp())

    def first_line():
        return (
            x for x in [1])
    out['first line'] = (first_line().gi_code.co_firstlineno
                         - first_line.__code__.co_firstlineno)

    def same_line():
        return (x for x in [1])
    out['same file'] = (same_line().gi_code.co_filename
                        == same_line.__code__.co_filename)
    g = same_line()
    out['one code object'] = g.gi_code is g.gi_code
    out['frame code'] = g.gi_frame.f_code is g.gi_code
    out['unstarted frame locals'] = list(g.gi_frame.f_locals)
    out['values'] = (list(over_param(3)), list(next(two_levels(4))),
                     list(walrus(5)), [f() for f in captured()])
    return out


EXPECTED = {
    'module level': ('<genexpr>', '<genexpr>', '0x23', 1, 0, 0, ('.0', 'x'), (), ()),
    'module-level class body': ('<genexpr>', 'AtModule.<genexpr>', '0x8000023', 1, 0, 0, ('.0', 'x'), (), ()),
    'free parameter': ('<genexpr>', '_results.<locals>.over_param.<locals>.<genexpr>', '0x33', 1, 0, 0, ('.0', 'x'), ('k',), ()),
    'tuple targets, two clauses': ('<genexpr>', '_results.<locals>.tuple_targets.<locals>.<genexpr>', '0x33', 1, 0, 0, ('.0', 'a', 'b', 'c'), (), ()),
    'target captured by a lambda': ('<genexpr>', '_results.<locals>.captured.<locals>.<genexpr>', '0x33', 1, 0, 0, ('.0',), (), ('x',)),
    'outer of two': ('<genexpr>', '_results.<locals>.two_levels.<locals>.<genexpr>', '0x33', 1, 0, 0, ('.0',), (), ('x',)),
    'inner of two': ('<genexpr>', '_results.<locals>.two_levels.<locals>.<genexpr>.<genexpr>', '0x33', 1, 0, 0, ('.0', 'y'), ('x',), ()),
    'first iterable runs outside': ('<genexpr>', '_results.<locals>.first_iterable.<locals>.<genexpr>', '0x33', 1, 0, 0, ('.0', 'x'), ('k',), ()),
    'inner first iterable runs here': ('<genexpr>', '_results.<locals>.inner_first_iterable.<locals>.<genexpr>', '0x33', 1, 0, 0, ('.0', 'x'), ('k',), ()),
    'inlined listcomp target': ('<genexpr>', '_results.<locals>.inlined.<locals>.<genexpr>', '0x33', 1, 0, 0, ('.0', 'x', 'y'), (), ()),
    'inlined target captured': ('<genexpr>', '_results.<locals>.inlined_captured.<locals>.<genexpr>', '0x33', 1, 0, 0, ('.0', 'x', 'y'), (), ('y',)),
    'walrus target is free': ('<genexpr>', '_results.<locals>.walrus.<locals>.<genexpr>', '0x33', 1, 0, 0, ('.0', 'x'), ('y',), ()),
    'declared global': ('<genexpr>', '_results.<locals>.declared_global.<locals>.<genexpr>', '0x33', 1, 0, 0, ('.0', 'x'), (), ()),
    'method self': ('<genexpr>', '_results.<locals>.K.m.<locals>.<genexpr>', '0x33', 1, 0, 0, ('.0', 'x'), ('self',), ()),
    'function-local class body': ('<genexpr>', '_results.<locals>.local_class.<locals>.L.<genexpr>', '0x8000033', 1, 0, 0, ('.0', 'x'), (), ()),
    'in a lambda': ('<genexpr>', '_results.<locals>.<lambda>.<locals>.<genexpr>', '0x33', 1, 0, 0, ('.0', 'x'), ('q',), ()),
    'wildcard target': ('<genexpr>', '_results.<locals>.wildcard.<locals>.<genexpr>', '0x33', 1, 0, 0, ('.0', '_'), (), ()),
    'wildcard free': ('<genexpr>', '_results.<locals>.wildcard_free.<locals>.<genexpr>', '0x33', 1, 0, 0, ('.0', 'x'), ('_',), ()),
    'wildcard cell': ('<genexpr>', '_results.<locals>.wildcard_cell.<locals>.<genexpr>', '0x33', 1, 0, 0, ('.0',), (), ('_',)),
    'code point order': ('<genexpr>', '_results.<locals>.code_point_order.<locals>.<genexpr>', '0x33', 1, 0, 0, ('.0', 'x'), ('B', '_c', 'a'), ()),
    'async': ('<genexpr>', '_results.<locals>.async_genexp.<locals>.<genexpr>', '0x213', 1, 0, 0, ('.0', 'x'), (), ()),
    'first line': 1,
    'same file': True,
    'one code object': True,
    'frame code': True,
    'unstarted frame locals': ['.0'],
    'values': ([3], [4], [5], [1]),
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
