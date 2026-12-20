"""PEP 563 writes ``and`` and ``or`` operands as CPython's C unparser does.

Under ``from __future__ import annotations`` an annotation is stored as
CPython's unparse of it, which Python/ast_unparse.c writes:
append_ast_boolop puts EVERY operand at one precedence level above the
operator, so ``a or b and c`` keeps no parentheses and ``a or (b or c)``
keeps its own.  Grail had ported ast._Unparser's rule instead, which raises
the level for each operand in turn, so ``x: A or B and C`` was stored as
``'A or (B and C)'`` (test_future_stmt's test_annotations).

Each annotation source is used as a function's return and argument
annotation and as a module and a class variable's, and the four must agree.

Checked as CONTROLS, already right and kept that way: ``ast.unparse``,
which is ast._Unparser and does write ``a or (b and c)``; FORWARDREF names;
and inspect.signature's defaults, which show the value.

Not checked: the STRING format, where CPython evaluates ``and`` and ``or``
on its stringifiers down to one operand and Grail renders the text (#2802).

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
    'Name1 and Name2 or Name3', 'Name1 and (Name2 or Name3)',
    'Name1 or Name2 and Name3', '(Name1 or Name2) and Name3',
    'Name1 and Name2 or Name3 and Name4', 'Name1 or Name2 and Name3 or Name4',
    'a + b + (c + d)', 'a * b * (c * d)', '(a ** b) ** c ** d',
    '~int and not v1 ^ 123 + v2 | True',
    # one operator, grouped either way
    'a or b or c', 'a or (b or c)', '(a or b) or c',
    'a and b and c', 'a and (b and c)', '(a and b) and c',
    # not, comparisons, arithmetic and conditionals as operands
    'not a and b', 'a and not b', 'not (a and b)', 'not (a or b) or c',
    'a or not b and c', 'a < b or c', 'a or b < c', 'a < b and c > d',
    '-a or b', 'a | b or c & d', 'a if b or c else d',
    '(a if b else c) or d', 'a or (b if c else d)',
    # a BoolOp inside another expression
    'f(a or b)', 'x[a and b]', '[a or b, c]', '(a or b, c and d)',
    '{a and b: c or d}', 'list[A or B and C]', 'Callable[[A or B], C and D]',
    '(a or b)[c]', '(a and b).c', '(a or b)(c)', '-(a or b)', '(a or b) + c',
    'a < (b or c)',
]

UNPARSE = ['a or b and c', 'a and b or c and d', 'a or (b or c)',
           '(a or b) or c', 'a and not b', 'not a and b', 'a or b < c']


def pep563(src):
    ns = {}
    exec(TEMPLATE.format(ann=src), ns)
    texts = (ns['f'].__annotations__['return'], ns['g'].__annotations__['arg'],
             ns['__annotations__']['var'], ns['C'].__annotations__['attr'])
    return texts[0] if len(set(texts)) == 1 else texts


def _forward_names(anns):
    out = {}
    for k, v in anns.items():
        if isinstance(v, annotationlib.ForwardRef):
            out[k] = 'ForwardRef(%r)' % v.__forward_arg__
        else:
            out[k] = repr(v)
    return out


def _results():
    out = {}
    for src in ANNOTATIONS:
        out['pep563 %r' % src] = pep563(src)
    for src in UNPARSE:
        out['ast.unparse %r' % src] = ast.unparse(ast.parse(src, mode='eval'))

    def h(x: A or B and C, y: A and (B or C), w: int or str): pass
    out['FORWARDREF'] = _forward_names(
        annotationlib.get_annotations(h, format=annotationlib.Format.FORWARDREF))

    def k(a=1 or 2 and 3, b=0 and 1 or 2, c=(0 or None) and 4): pass
    out['signature defaults'] = str(inspect.signature(k))
    return out


EXPECTED = {
    "pep563 'Name1 and Name2 or Name3'": 'Name1 and Name2 or Name3',
    "pep563 'Name1 and (Name2 or Name3)'": 'Name1 and (Name2 or Name3)',
    "pep563 'Name1 or Name2 and Name3'": 'Name1 or Name2 and Name3',
    "pep563 '(Name1 or Name2) and Name3'": '(Name1 or Name2) and Name3',
    "pep563 'Name1 and Name2 or Name3 and Name4'": 'Name1 and Name2 or Name3 and Name4',
    "pep563 'Name1 or Name2 and Name3 or Name4'": 'Name1 or Name2 and Name3 or Name4',
    "pep563 'a + b + (c + d)'": 'a + b + (c + d)',
    "pep563 'a * b * (c * d)'": 'a * b * (c * d)',
    "pep563 '(a ** b) ** c ** d'": '(a ** b) ** c ** d',
    "pep563 '~int and not v1 ^ 123 + v2 | True'": '~int and not v1 ^ 123 + v2 | True',
    "pep563 'a or b or c'": 'a or b or c',
    "pep563 'a or (b or c)'": 'a or (b or c)',
    "pep563 '(a or b) or c'": '(a or b) or c',
    "pep563 'a and b and c'": 'a and b and c',
    "pep563 'a and (b and c)'": 'a and (b and c)',
    "pep563 '(a and b) and c'": '(a and b) and c',
    "pep563 'not a and b'": 'not a and b',
    "pep563 'a and not b'": 'a and not b',
    "pep563 'not (a and b)'": 'not (a and b)',
    "pep563 'not (a or b) or c'": 'not (a or b) or c',
    "pep563 'a or not b and c'": 'a or not b and c',
    "pep563 'a < b or c'": 'a < b or c',
    "pep563 'a or b < c'": 'a or b < c',
    "pep563 'a < b and c > d'": 'a < b and c > d',
    "pep563 '-a or b'": '-a or b',
    "pep563 'a | b or c & d'": 'a | b or c & d',
    "pep563 'a if b or c else d'": 'a if b or c else d',
    "pep563 '(a if b else c) or d'": '(a if b else c) or d',
    "pep563 'a or (b if c else d)'": 'a or (b if c else d)',
    "pep563 'f(a or b)'": 'f(a or b)',
    "pep563 'x[a and b]'": 'x[a and b]',
    "pep563 '[a or b, c]'": '[a or b, c]',
    "pep563 '(a or b, c and d)'": '(a or b, c and d)',
    "pep563 '{a and b: c or d}'": '{a and b: c or d}',
    "pep563 'list[A or B and C]'": 'list[A or B and C]',
    "pep563 'Callable[[A or B], C and D]'": 'Callable[[A or B], C and D]',
    "pep563 '(a or b)[c]'": '(a or b)[c]',
    "pep563 '(a and b).c'": '(a and b).c',
    "pep563 '(a or b)(c)'": '(a or b)(c)',
    "pep563 '-(a or b)'": '-(a or b)',
    "pep563 '(a or b) + c'": '(a or b) + c',
    "pep563 'a < (b or c)'": 'a < (b or c)',
    "ast.unparse 'a or b and c'": 'a or (b and c)',
    "ast.unparse 'a and b or c and d'": 'a and b or (c and d)',
    "ast.unparse 'a or (b or c)'": 'a or (b or c)',
    "ast.unparse '(a or b) or c'": '(a or b) or c',
    "ast.unparse 'a and not b'": 'a and (not b)',
    "ast.unparse 'not a and b'": 'not a and b',
    "ast.unparse 'a or b < c'": 'a or b < c',
    'FORWARDREF': {'x': "ForwardRef('A')", 'y': "ForwardRef('B')", 'w': "<class 'int'>"},
    'signature defaults': '(a=1, b=2, c=None)',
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
