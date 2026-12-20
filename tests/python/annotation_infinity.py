"""Under ``from __future__ import annotations`` an infinite number is 1e309.

PEP 563 stores each annotation as CPython's unparse of the expression as
parsed (Python/ast_unparse.c).  Its append_repr writes a constant's repr,
except that ``inf`` becomes ``1e309`` in an infinite float and in any
complex: 1e309 is the literal that evaluates to infinity, so the text reads
back as the same number, where ``inf`` reads back as a name.  So ``x:
1e1000`` is stored as ``'1e309'`` and ``x: 3+1e1000j`` as ``'3 + 1e309j'``.
Grail stored ``'inf'`` and ``'3 + infj'`` (test_future_stmt's
test_infinity_numbers).

Each source is used as a function's return and argument annotation and as a
module and a class variable's, and the four must agree, as in
test_future_stmt.  A string ``'inf'`` is left alone.

Checked as CONTROLS, already right and kept that way: the STRING format,
where a constant at the root is its value's repr (``inf``), and
inspect.signature, which prints a default's value (``(a=inf)``).

Not checked: a STRING-format annotation where CPython's optimizer folds a
constant expression first (``3+1e1000j`` is ``'(3+infj)'`` there) or that
holds an infinity inside a larger expression (``list[1e1000]`` is
``'list[1e309]'``).  Grail renders that format from the tree without
folding, and answers ``'3 + infj'`` and ``'list[inf]'``.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import annotationlib
import inspect
import sys

TEMPLATE = """from __future__ import annotations
def f() -> {ann}: pass
def g(arg: {ann}): pass
var: {ann}
class C:
    attr: {ann}
"""

SOURCES = ['1e1000', '1e1000j', '-1e1000', '3+1e1000j', '(1e1000, 1e1000j)', "'inf'",
           "('inf', 1e1000, 'infxxx', 1e1000j)", '(1e1000, (1e1000j,))', 'list[1e1000]',
           '{1e1000: 1e1000j}', '[1e1000, -1e1000j]', 'x[1e1000:]', 'f(1e1000, k=1e1000j)',
           '1e1000 if x else -1e1000', 'a + 1e1000 * 2', '2 ** 1e1000', '-(1e1000)',
           # controls: finite numbers, and text that only looks like infinity
           '1e308 * 10', '1.5', '2j', '-0.0', '1e-1000', "float('inf')", 'inf', "b'inf'", '0'
           ]


def pep563(src):
    ns = {}
    exec(TEMPLATE.format(ann=src), ns)
    texts = (ns['f'].__annotations__['return'], ns['g'].__annotations__['arg'],
             ns['__annotations__']['var'], ns['C'].__annotations__['attr'])
    return texts[0] if len(set(texts)) == 1 else texts


def _results():
    out = {}
    for src in SOURCES:
        out['pep563 ' + src] = pep563(src)

    def h(x: 1e1000, y: 1e1000j, z: -1e1000, u: (1e1000, 'inf'), t: 1.5): pass
    out['STRING format'] = annotationlib.get_annotations(h, format=annotationlib.Format.STRING)

    def k(a=1e1000, b=-1e1000, c=1e1000j, d=(1e1000,), e=[1e1000], m={1e1000: 1}): pass
    out['signature defaults'] = str(inspect.signature(k))
    return out


EXPECTED = {
    'pep563 1e1000': '1e309',
    'pep563 1e1000j': '1e309j',
    'pep563 -1e1000': '-1e309',
    'pep563 3+1e1000j': '3 + 1e309j',
    'pep563 (1e1000, 1e1000j)': '(1e309, 1e309j)',
    "pep563 'inf'": "'inf'",
    "pep563 ('inf', 1e1000, 'infxxx', 1e1000j)": "('inf', 1e309, 'infxxx', 1e309j)",
    'pep563 (1e1000, (1e1000j,))': '(1e309, (1e309j,))',
    'pep563 list[1e1000]': 'list[1e309]',
    'pep563 {1e1000: 1e1000j}': '{1e309: 1e309j}',
    'pep563 [1e1000, -1e1000j]': '[1e309, -1e309j]',
    'pep563 x[1e1000:]': 'x[1e309:]',
    'pep563 f(1e1000, k=1e1000j)': 'f(1e309, k=1e309j)',
    'pep563 1e1000 if x else -1e1000': '1e309 if x else -1e309',
    'pep563 a + 1e1000 * 2': 'a + 1e309 * 2',
    'pep563 2 ** 1e1000': '2 ** 1e309',
    'pep563 -(1e1000)': '-1e309',
    'pep563 1e308 * 10': '1e+308 * 10',
    'pep563 1.5': '1.5',
    'pep563 2j': '2j',
    'pep563 -0.0': '-0.0',
    'pep563 1e-1000': '0.0',
    "pep563 float('inf')": "float('inf')",
    'pep563 inf': 'inf',
    "pep563 b'inf'": "b'inf'",
    'pep563 0': '0',
    'STRING format': {'x': 'inf', 'y': 'infj', 'z': '-inf', 'u': "(inf, 'inf')", 't': '1.5'},
    'signature defaults': '(a=inf, b=-inf, c=infj, d=(inf,), e=[inf], m={inf: 1})',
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
