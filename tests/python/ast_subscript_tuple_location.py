"""A subscript's tuple of indices starts at its first index.

``x[a, b]`` subscripts ``x`` with the tuple ``a, b``, and CPython's slices
rule spans that tuple from its first index to its last (or the trailing
comma), so ast.parse gives it col_offset 2.  Grail started it at the LAST
index, col_offset 5: the parser took the token before its position once every
index had been read.  ``x[*b]``, a one-element tuple by PEP 646, had the
same fault.  The ends were right.

Each check is the location (lineno, col_offset, end_lineno, end_col_offset)
of every subscript's slice in a source, or a whole tree with its positions.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import ast
import sys

SOURCES = [
    "x[a, b]",
    "x[a, b,]",
    "x[a,]",
    "x[ a , b ]",
    "x[*b]",
    "x[*b,]",
    "x[a, *b]",
    "x[1:2, 3]",
    "x[a:b, ::c]",
    "x[a,\n  b]",
    "x[a][b, c]",
    "x[y[a, b], c]",
    "del x[a, b]",
    "x[a, b] = 1",
    "x[a, b] += 1",
    "f(x[a, b])",
    "class C(G[T, U]): pass",
    "def f() -> dict[str, int]: pass",
    # not tuples, unchanged
    "x[(a, b)]",
    "x[a:b]",
    "x[a]",
]


def slices(source):
    try:
        tree = ast.parse(source)
    except SyntaxError as e:
        return '%s: %s' % (type(e).__name__, e)
    return [(type(n.slice).__name__, n.slice.lineno, n.slice.col_offset,
             n.slice.end_lineno, n.slice.end_col_offset)
            for n in ast.walk(tree) if isinstance(n, ast.Subscript)]


def _results():
    results = {}
    for i, src in enumerate(SOURCES):
        results['%02d %r' % (i, src)] = slices(src)
    results['the tree'] = ast.dump(ast.parse('x[a:b, *c]').body[0].value,
                                   include_attributes=True)
    results['eval mode'] = ast.dump(ast.parse('x[a, b]', mode='eval').body.slice,
                                    include_attributes=True)
    return results


EXPECTED = {
    "00 'x[a, b]'": [('Tuple', 1, 2, 1, 6)],
    "01 'x[a, b,]'": [('Tuple', 1, 2, 1, 7)],
    "02 'x[a,]'": [('Tuple', 1, 2, 1, 4)],
    "03 'x[ a , b ]'": [('Tuple', 1, 3, 1, 8)],
    "04 'x[*b]'": [('Tuple', 1, 2, 1, 4)],
    "05 'x[*b,]'": [('Tuple', 1, 2, 1, 5)],
    "06 'x[a, *b]'": [('Tuple', 1, 2, 1, 7)],
    "07 'x[1:2, 3]'": [('Tuple', 1, 2, 1, 8)],
    "08 'x[a:b, ::c]'": [('Tuple', 1, 2, 1, 10)],
    "09 'x[a,\\n  b]'": [('Tuple', 1, 2, 2, 3)],
    "10 'x[a][b, c]'": [('Tuple', 1, 5, 1, 9), ('Name', 1, 2, 1, 3)],
    "11 'x[y[a, b], c]'": [('Tuple', 1, 2, 1, 12), ('Tuple', 1, 4, 1, 8)],
    "12 'del x[a, b]'": [('Tuple', 1, 6, 1, 10)],
    "13 'x[a, b] = 1'": [('Tuple', 1, 2, 1, 6)],
    "14 'x[a, b] += 1'": [('Tuple', 1, 2, 1, 6)],
    "15 'f(x[a, b])'": [('Tuple', 1, 4, 1, 8)],
    "16 'class C(G[T, U]): pass'": [('Tuple', 1, 10, 1, 14)],
    "17 'def f() -> dict[str, int]: pass'": [('Tuple', 1, 16, 1, 24)],
    "18 'x[(a, b)]'": [('Tuple', 1, 2, 1, 8)],
    "19 'x[a:b]'": [('Slice', 1, 2, 1, 5)],
    "20 'x[a]'": [('Name', 1, 2, 1, 3)],
    'the tree': "Subscript(value=Name(id='x', ctx=Load(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1), slice=Tuple(elts=[Slice(lower=Name(id='a', ctx=Load(), lineno=1, col_offset=2, end_lineno=1, end_col_offset=3), upper=Name(id='b', ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), lineno=1, col_offset=2, end_lineno=1, end_col_offset=5), Starred(value=Name(id='c', ctx=Load(), lineno=1, col_offset=8, end_lineno=1, end_col_offset=9), ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=9)], ctx=Load(), lineno=1, col_offset=2, end_lineno=1, end_col_offset=9), ctx=Load(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=10)",
    'eval mode': "Tuple(elts=[Name(id='a', ctx=Load(), lineno=1, col_offset=2, end_lineno=1, end_col_offset=3), Name(id='b', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6)], ctx=Load(), lineno=1, col_offset=2, end_lineno=1, end_col_offset=6)",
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
