"""A generator expression that is a call's only argument spans the call's parentheses.

CPython gives such a genexp's AST node the extent of the call's parentheses:
it starts at the ``(`` and ends after the ``)``.  Grail gave it the position
of the last token of its clauses (#2950).  The node's line is also what the
expression's code object reports as ``co_firstlineno`` (#2959), which the
last cases check.

Each case parses a source string and reports the genexp node's
(lineno, col_offset, end_lineno, end_col_offset).  A parenthesized genexp
already agreed; it is checked beside the call forms.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import ast
import sys


def genexps(src):
    return [(n.lineno, n.col_offset, n.end_lineno, n.end_col_offset)
            for n in ast.walk(ast.parse(src)) if isinstance(n, ast.GeneratorExp)]


CASES = {
    'one line': 'f(x for x in y)',
    'across lines': 'f(\n x for x in y)',
    'closing paren on its own line': 'f(x for x in y\n  )',
    'method call': 'o.m(  x for x in y)',
    'nested call': 'f(g(x for x in y))',
    'in an argument of a call': 'f(1, g(x for x in y))',
    'decorator': '@d(x for x in y)\ndef h(): pass',
    'two clauses and a condition': 'f(x for x in y if x for z in x)',
    'async clause': 'async def a():\n    f(x async for x in y)',
    'parenthesized, for comparison': '(\n x for x in y)',
    'parenthesized argument': 'f((x for x in y))',
}


# The generator each source binds to ``g``; its code object's first line is
# the genexp node's line.
CODE_CASES = {
    'code object first line, across lines':
        'g = f(\n    x for x in [1])',
    'code object first line, closing paren on its own line':
        'g = f(x\n      for x in [1]\n      )',
}


def first_line(src):
    ns = {}
    exec('def f(a):\n    return a\n' + src + '\n', ns)
    return ns['g'].gi_code.co_firstlineno


def _results():
    out = {k: genexps(v) for k, v in CASES.items()}
    out.update({k: first_line(v) for k, v in CODE_CASES.items()})
    return out


EXPECTED = {
    'one line': [(1, 1, 1, 15)],
    'across lines': [(1, 1, 2, 14)],
    'closing paren on its own line': [(1, 1, 2, 3)],
    'method call': [(1, 3, 1, 19)],
    'nested call': [(1, 3, 1, 17)],
    'in an argument of a call': [(1, 6, 1, 20)],
    'decorator': [(1, 2, 1, 16)],
    'two clauses and a condition': [(1, 1, 1, 31)],
    'async clause': [(2, 5, 2, 25)],
    'parenthesized, for comparison': [(1, 0, 2, 14)],
    'parenthesized argument': [(1, 2, 1, 16)],
    'code object first line, across lines': 3,
    'code object first line, closing paren on its own line': 3,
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
