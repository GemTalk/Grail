"""A one-element tuple subscript keeps its comma in annotation text.

A tuple slice is written without its parentheses, ``x[a, b]``, but a
ONE-element tuple keeps its comma: ``x[a,]`` indexes with a tuple and
``x[a]`` does not.  Both of CPython's unparsers write it that way
(Python/ast_unparse.c's append_ast_tuple and ast._Unparser.items_view), and
``x[*Ts]``, whose slice is a one-element tuple too, comes out ``x[*Ts,]``.
Grail's annotation unparser (AbstractNode >> ___unparseOn___:prec:) dropped
the comma, so under ``from __future__ import annotations`` ``x: set[str,]``
was stored as ``'set[str]'``, a different subscript (test_future_stmt's
test_annotations), and the STRING format did the same.

Each annotation source is used as a function's return and argument
annotation and as a module and a class variable's, and the four must agree.

Checked as CONTROLS, already right and kept that way: ``ast.unparse``,
which is the vendored ast._Unparser; FORWARDREF; a tuple of two or more,
an empty tuple and a parenthesised tuple element; inspect.signature's
defaults, which show the value.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import annotationlib
import ast
import inspect
import sys

TEMPLATE = """from __future__ import annotations
def f() -> {ann}: pass
def g(arg: {ann}): pass
var: {ann}
class C:
    attr: {ann}
"""

ANNOTATIONS = [
    # test_annotations' own cases
    'set[str,]', 'slice[:,]', 'slice[1:2,]', 'slice[1:2:3,]', 'slice[*Ts,]',
    # the same tuple, written other ways
    'set[(str,)]', 'slice[*Ts]', 'slice[(*Ts,)]', 'x[a,]', 'x[1,]', "x['a',]",
    'x[...,]', 'x[-a,]', 'x[a or b,]', 'x[a if b else c,]', 'x[(a, b),]',
    # nested and chained
    'x[a][b,]', 'x[a,][b]', 'x[y[z,],]', 'list[set[str,]]',
    'Callable[[int], tuple[int,]]',
    # controls: not a one-element tuple
    'x[a]', 'x[a, b]', 'x[(a, b)]', 'x[()]', 'x[(a,), b]', 'x[a:b, c]',
    'x[*Ts, int]', 'tuple[str, ...]',
]

UNPARSE = ['set[str,]', 'slice[1:2,]', 'slice[*Ts]', 'x[(a,)]', 'x[a, b]', 'x[()]']


def pep563(src):
    ns = {}
    exec(TEMPLATE.format(ann=src), ns)
    texts = (ns['f'].__annotations__['return'], ns['g'].__annotations__['arg'],
             ns['__annotations__']['var'], ns['C'].__annotations__['attr'])
    return texts[0] if len(set(texts)) == 1 else texts


def _forward(anns):
    return {k: ('ForwardRef(%r)' % v.__forward_arg__
                if isinstance(v, annotationlib.ForwardRef) else repr(v))
            for k, v in anns.items()}


def _results():
    out = {}
    for src in ANNOTATIONS:
        out['pep563 %r' % src] = pep563(src)
    for src in UNPARSE:
        out['ast.unparse %r' % src] = ast.unparse(ast.parse(src, mode='eval'))

    def h(a: set[str,], b: x[a:b,], c: tuple[int,], d: dict[str, int],
          e: x[*Ts], f: x[()], g: list[set[str,]], i: x[(a, b),]): pass
    out['STRING format'] = annotationlib.get_annotations(
        h, format=annotationlib.Format.STRING)
    out['FORWARDREF'] = _forward(annotationlib.get_annotations(
        h, format=annotationlib.Format.FORWARDREF))

    def k(a=(1,), b=[(2,)], c={3: (4,)}): pass
    out['signature defaults'] = str(inspect.signature(k))
    return out


EXPECTED = {
    "pep563 'set[str,]'": 'set[str,]',
    "pep563 'slice[:,]'": 'slice[:,]',
    "pep563 'slice[1:2,]'": 'slice[1:2,]',
    "pep563 'slice[1:2:3,]'": 'slice[1:2:3,]',
    "pep563 'slice[*Ts,]'": 'slice[*Ts,]',
    "pep563 'set[(str,)]'": 'set[str,]',
    "pep563 'slice[*Ts]'": 'slice[*Ts,]',
    "pep563 'slice[(*Ts,)]'": 'slice[*Ts,]',
    "pep563 'x[a,]'": 'x[a,]',
    "pep563 'x[1,]'": 'x[1,]',
    'pep563 "x[\'a\',]"': "x['a',]",
    "pep563 'x[...,]'": 'x[...,]',
    "pep563 'x[-a,]'": 'x[-a,]',
    "pep563 'x[a or b,]'": 'x[a or b,]',
    "pep563 'x[a if b else c,]'": 'x[a if b else c,]',
    "pep563 'x[(a, b),]'": 'x[(a, b),]',
    "pep563 'x[a][b,]'": 'x[a][b,]',
    "pep563 'x[a,][b]'": 'x[a,][b]',
    "pep563 'x[y[z,],]'": 'x[y[z,],]',
    "pep563 'list[set[str,]]'": 'list[set[str,]]',
    "pep563 'Callable[[int], tuple[int,]]'": 'Callable[[int], tuple[int,]]',
    "pep563 'x[a]'": 'x[a]',
    "pep563 'x[a, b]'": 'x[a, b]',
    "pep563 'x[(a, b)]'": 'x[a, b]',
    "pep563 'x[()]'": 'x[()]',
    "pep563 'x[(a,), b]'": 'x[(a,), b]',
    "pep563 'x[a:b, c]'": 'x[a:b, c]',
    "pep563 'x[*Ts, int]'": 'x[*Ts, int]',
    "pep563 'tuple[str, ...]'": 'tuple[str, ...]',
    "ast.unparse 'set[str,]'": 'set[str,]',
    "ast.unparse 'slice[1:2,]'": 'slice[1:2,]',
    "ast.unparse 'slice[*Ts]'": 'slice[*Ts,]',
    "ast.unparse 'x[(a,)]'": 'x[a,]',
    "ast.unparse 'x[a, b]'": 'x[a, b]',
    "ast.unparse 'x[()]'": 'x[()]',
    'STRING format': {'a': 'set[str,]', 'b': 'x[a:b,]', 'c': 'tuple[int,]', 'd': 'dict[str, int]', 'e': 'x[*Ts,]', 'f': 'x[()]', 'g': 'list[set[str,]]', 'i': 'x[(a, b),]'},
    'FORWARDREF': {'a': 'set[str]', 'b': "ForwardRef('x[a:b,]')", 'c': 'tuple[int]', 'd': 'dict[str, int]', 'e': "ForwardRef('x[*Ts,]')", 'f': "ForwardRef('x[()]')", 'g': 'list[set[str]]', 'i': "ForwardRef('x[(a, b),]')"},
    'signature defaults': '(a=(1,), b=[(2,)], c={3: (4,)})',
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
