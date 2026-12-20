"""code.co_freevars is sorted by code point.

CPython sorts a function's free variable names by code point, so upper
case comes before ``_`` and ``_`` before lower case, and a non-ASCII letter
after all of them.  Grail sorted them with GemStone's string collation,
which ignores case: ``('B', 'Z', '_b', 'a')`` came out
``('_b', 'a', 'B', 'Z')`` (#2821).

The same list orders the function's closure cells, so each case also pairs
the names with the cells' contents: they must still match.

Not checked: the ORDER of locals(), only its contents.  CPython orders it as
co_varnames, then the cells, then the free variables, and Grail's
co_varnames does not list the locals yet (#1698).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def pairs(f):
    return tuple(zip(f.__code__.co_freevars,
                     (c.cell_contents for c in f.__closure__ or ())))


def _results():
    out = {}

    def mixed_case():
        a = 1; Z = 2; _b = 3; B = 4
        def g(): return a, Z, _b, B
        return g
    out['mixed case'] = mixed_case().__code__.co_freevars
    out['mixed case cells'] = pairs(mixed_case())

    def underscores():
        _y = 1; __x = 2; x_ = 3; X = 4; x = 5
        def g(): return _y, __x, x_, X, x
        return g
    out['underscores'] = underscores().__code__.co_freevars
    out['underscores cells'] = pairs(underscores())

    def non_ascii():
        zeta = 1; été = 2; ete = 3; É = 4; E = 5
        def g(): return zeta, été, ete, É, E
        return g
    out['non-ASCII'] = non_ascii().__code__.co_freevars
    out['non-ASCII cells'] = pairs(non_ascii())

    def digits():
        a10 = 1; a9 = 2; a1 = 3; A1 = 4
        def g(): return a10, a9, a1, A1
        return g
    out['digits'] = digits().__code__.co_freevars
    out['digits cells'] = pairs(digits())

    def prefixes():
        ab = 1; a = 2; abc = 3; aB = 4
        def g(): return ab, a, abc, aB
        return g
    out['prefixes'] = prefixes().__code__.co_freevars
    out['prefixes cells'] = pairs(prefixes())

    def through_middle():
        b = 1; A = 2
        def mid():
            def g(): return b, A
            return g
        return mid
    out['through the scope between'] = through_middle().__code__.co_freevars
    out['innermost'] = through_middle()().__code__.co_freevars
    out['innermost cells'] = pairs(through_middle()())

    def with_locals():
        b = 1; A = 2; _c = 3
        def g():
            b; A; _c
            return sorted(locals().items())
        def h(): return b, A, _c
        return g, h
    out['locals sees the values'] = with_locals()[0]()
    out['locals cells'] = pairs(with_locals()[1])
    return out


EXPECTED = {
    'mixed case': ('B', 'Z', '_b', 'a'),
    'mixed case cells': (('B', 4), ('Z', 2), ('_b', 3), ('a', 1)),
    'underscores': ('X', '__x', '_y', 'x', 'x_'),
    'underscores cells': (('X', 4), ('__x', 2), ('_y', 1), ('x', 5), ('x_', 3)),
    'non-ASCII': ('E', 'ete', 'zeta', 'É', 'été'),
    'non-ASCII cells': (('E', 5), ('ete', 3), ('zeta', 1), ('É', 4), ('été', 2)),
    'digits': ('A1', 'a1', 'a10', 'a9'),
    'digits cells': (('A1', 4), ('a1', 3), ('a10', 1), ('a9', 2)),
    'prefixes': ('a', 'aB', 'ab', 'abc'),
    'prefixes cells': (('a', 2), ('aB', 4), ('ab', 1), ('abc', 3)),
    'through the scope between': ('A', 'b'),
    'innermost': ('A', 'b'),
    'innermost cells': (('A', 2), ('b', 1)),
    'locals sees the values': [('A', 2), ('_c', 3), ('b', 1)],
    'locals cells': (('A', 2), ('_c', 3), ('b', 1)),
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
