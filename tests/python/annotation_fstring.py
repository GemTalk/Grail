"""f-strings in annotation text, as CPython writes them.

Under ``from __future__ import annotations`` an annotation is stored as
CPython's C unparser (Python/ast_unparse.c) writes it, and it writes an
f-string from its JoinedStr: ``f`` and the repr of a body in which each
literal piece has its braces doubled and each field is ``{expr!c:spec}``
(append_joinedstr, build_ftstring_body, append_formattedvalue).  So
``x: f'{a=}'`` is stored as ``f'a={a!r}'``, and ``'a' f'{x}' 'b'`` as
``f'a{x}b'``.

Grail compiles an f-string by lowering it at parse time to calls of
``___fformat___`` joined by ``+``, and the annotation unparser wrote that
lowering: ``x: f'{a!r}'`` was stored as ``"___fformat___(a, 'r', '')"``
(test_future_stmt's test_annotations and test_annotations_symbol_table).
It now walks the lowering back to the f-string.

The C unparser's details, each checked here:

- a field's expression is one level above TEST, so a conditional or a
  tuple is parenthesised and an ``or`` is not;
- an expression that starts with a brace is spaced from the field's own
  (``{ {1: 2}}``);
- the debug form ``{x=}`` is its text and a ``!r`` field (``x={x!r}``);
- a spec is written as a body of its own, its fields included, and an
  empty spec the source gave keeps its colon (``{x:}``);
- the quotes are repr's, so a field holding a single-quoted string makes
  the whole f-string double-quoted.

Each annotation source is used as a function's return and argument
annotation and as a module and a class variable's, and the four must agree.

Checked as CONTROLS, already right and kept that way: the VALUES of the
same f-strings at run time (``{x:}`` formats as ``{x}`` does);
``ast.unparse``, which reads ast.parse's JoinedStr; inspect.signature's
defaults, which show the value.

Not checked: a lambda or a comprehension inside a field, which the
unparser writes once it knows them; the STRING format and FORWARDREF, where
CPython refuses an f-string with a field (``Cannot stringify annotation
containing string formatting``) and Grail answers text (#2802).

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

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
    # test_annotations' own cases (no lambda or comprehension in a field)
    "f'f-string without formatted values is just a string'",
    "f'{{NOT a formatted value}}'",
    "f'some f-string with {a} {few():.2f} {formatted.values!r}'",
    "f\"{f'{nested} inner'} outer\"",
    "f'{x}'", "f'{x!r}'", "f'{x!a}'",
    # conversions, the debug form, specs
    "f'{x!s}'", "f'{x=}'", "f'{x = }'", "f'{x=!s}'", "f'{x=:>5}'",
    "f'{x:{w}}'", "f'{x:{w}.{p}f}'", "f'{x:>{w}}'", "f'{x!r:^10}'", "f'{x:}'",
    "f'{x:%H:%M}'", "f'{x:\\n}'", "f'{3:{{x}}}'", "f'{x:{y:{z}}}'",
    # empty, field-less and concatenated
    "f''", "f'a'", "'a' f'{x}' 'b'", "f'a' f'b'", "f'{x}' f'{y}'", "f'it''s'",
    # literal text: braces, escapes, raw strings, non-ASCII, triple quotes
    "f'{{}}'", "f'{x}}}'", "f'{x}\\n'", "f'tab\\t{x}'", "f'\\u00e9{x}'",
    "f'\\u4e2d{x}'", "rf'\\d{x}'", "fr'{x}\\n'", "f'''{x}\n'''",
    # field expressions and their precedence
    "f'{ {1: 2}}'", "f'{ {1, 2}}'", "f'{(1, 2)}'", "f'{x, y}'",
    "f'{a if b else c}'", "f'{x or y}'", "f'{\"q\"}'", "f\"{'q'}\"",
    "f'{a[b]}'", "f'{a.b}'", "f'{a(b)}'", "f'{-a}'", "f'{a + b}'", "f'{a!r}{b!s}'",
    # an f-string among other expressions; the source's own ``+'' stays
    "x[f'{y}']", "f'{x}' + 'a'", "'a' + f'{x}'", "f'{x}'.y", "f'{x}'[0]",
    "list[f'{x}']",
]

UNPARSE = ["f'{x=}'", "'a' f'{x!r:>{w}}' 'b'", "f'{x:}'", "f'{ {1: 2}}'"]


def pep563(src):
    ns = {}
    exec(TEMPLATE.format(ann=src), ns)
    texts = (ns['f'].__annotations__['return'], ns['g'].__annotations__['arg'],
             ns['__annotations__']['var'], ns['C'].__annotations__['attr'])
    return texts[0] if len(set(texts)) == 1 else texts


def _results():
    out = {}
    for src in ANNOTATIONS:
        out['pep563 %r' % src] = pep563(src)
    for src in UNPARSE:
        out['ast.unparse %r' % src] = ast.unparse(ast.parse(src, mode='eval'))

    x, w, p, y, z = 3.14159, 9, 2, 5, 'd'
    out['values'] = [f'{x:}', f'{x}', f'{x=:}', f'{x=}', f'{x:{w}.{p}f}', f'{x!r:>{w}}',
                     f'{y:{z}}', 'a' f'{y}' 'b', f'{ {1: 2}}', f'{y, y}', f'{{}}']

    def k(a=f'{y}', b=f'{y!r:>3}', c=f'p', d=f'{y=}'): pass
    out['signature defaults'] = str(inspect.signature(k))
    return out


EXPECTED = {
    'pep563 "f\'f-string without formatted values is just a string\'"': "f'f-string without formatted values is just a string'",
    'pep563 "f\'{{NOT a formatted value}}\'"': "f'{{NOT a formatted value}}'",
    'pep563 "f\'some f-string with {a} {few():.2f} {formatted.values!r}\'"': "f'some f-string with {a} {few():.2f} {formatted.values!r}'",
    'pep563 \'f"{f\\\'{nested} inner\\\'} outer"\'': 'f"{f\'{nested} inner\'} outer"',
    'pep563 "f\'{x}\'"': "f'{x}'",
    'pep563 "f\'{x!r}\'"': "f'{x!r}'",
    'pep563 "f\'{x!a}\'"': "f'{x!a}'",
    'pep563 "f\'{x!s}\'"': "f'{x!s}'",
    'pep563 "f\'{x=}\'"': "f'x={x!r}'",
    'pep563 "f\'{x = }\'"': "f'x = {x!r}'",
    'pep563 "f\'{x=!s}\'"': "f'x={x!s}'",
    'pep563 "f\'{x=:>5}\'"': "f'x={x:>5}'",
    'pep563 "f\'{x:{w}}\'"': "f'{x:{w}}'",
    'pep563 "f\'{x:{w}.{p}f}\'"': "f'{x:{w}.{p}f}'",
    'pep563 "f\'{x:>{w}}\'"': "f'{x:>{w}}'",
    'pep563 "f\'{x!r:^10}\'"': "f'{x!r:^10}'",
    'pep563 "f\'{x:}\'"': "f'{x:}'",
    'pep563 "f\'{x:%H:%M}\'"': "f'{x:%H:%M}'",
    'pep563 "f\'{x:\\\\n}\'"': "f'{x:\\n}'",
    'pep563 "f\'{3:{{x}}}\'"': "f'{3:{ {x}}}'",
    'pep563 "f\'{x:{y:{z}}}\'"': "f'{x:{y:{z}}}'",
    'pep563 "f\'\'"': "f''",
    'pep563 "f\'a\'"': "f'a'",
    'pep563 "\'a\' f\'{x}\' \'b\'"': "f'a{x}b'",
    'pep563 "f\'a\' f\'b\'"': "f'ab'",
    'pep563 "f\'{x}\' f\'{y}\'"': "f'{x}{y}'",
    'pep563 "f\'it\'\'s\'"': "f'its'",
    'pep563 "f\'{{}}\'"': "f'{{}}'",
    'pep563 "f\'{x}}}\'"': "f'{x}}}'",
    'pep563 "f\'{x}\\\\n\'"': "f'{x}\\n'",
    'pep563 "f\'tab\\\\t{x}\'"': "f'tab\\t{x}'",
    'pep563 "f\'\\\\u00e9{x}\'"': "f'é{x}'",
    'pep563 "f\'\\\\u4e2d{x}\'"': "f'中{x}'",
    'pep563 "rf\'\\\\d{x}\'"': "f'\\\\d{x}'",
    'pep563 "fr\'{x}\\\\n\'"': "f'{x}\\\\n'",
    'pep563 "f\'\'\'{x}\\n\'\'\'"': "f'{x}\\n'",
    'pep563 "f\'{ {1: 2}}\'"': "f'{ {1: 2}}'",
    'pep563 "f\'{ {1, 2}}\'"': "f'{ {1, 2}}'",
    'pep563 "f\'{(1, 2)}\'"': "f'{(1, 2)}'",
    'pep563 "f\'{x, y}\'"': "f'{(x, y)}'",
    'pep563 "f\'{a if b else c}\'"': "f'{(a if b else c)}'",
    'pep563 "f\'{x or y}\'"': "f'{x or y}'",
    'pep563 \'f\\\'{"q"}\\\'\'': 'f"{\'q\'}"',
    'pep563 \'f"{\\\'q\\\'}"\'': 'f"{\'q\'}"',
    'pep563 "f\'{a[b]}\'"': "f'{a[b]}'",
    'pep563 "f\'{a.b}\'"': "f'{a.b}'",
    'pep563 "f\'{a(b)}\'"': "f'{a(b)}'",
    'pep563 "f\'{-a}\'"': "f'{-a}'",
    'pep563 "f\'{a + b}\'"': "f'{a + b}'",
    'pep563 "f\'{a!r}{b!s}\'"': "f'{a!r}{b!s}'",
    'pep563 "x[f\'{y}\']"': "x[f'{y}']",
    'pep563 "f\'{x}\' + \'a\'"': "f'{x}' + 'a'",
    'pep563 "\'a\' + f\'{x}\'"': "'a' + f'{x}'",
    'pep563 "f\'{x}\'.y"': "f'{x}'.y",
    'pep563 "f\'{x}\'[0]"': "f'{x}'[0]",
    'pep563 "list[f\'{x}\']"': "list[f'{x}']",
    'ast.unparse "f\'{x=}\'"': "f'x={x!r}'",
    'ast.unparse "\'a\' f\'{x!r:>{w}}\' \'b\'"': "f'a{x!r:>{w}}b'",
    'ast.unparse "f\'{x:}\'"': "f'{x:}'",
    'ast.unparse "f\'{ {1: 2}}\'"': "f'{ {1: 2}}'",
    'values': ['3.14159', '3.14159', 'x=3.14159', 'x=3.14159', '     3.14', '  3.14159', '5', 'a5b', '{1: 2}', '(5, 5)', '{}'],
    'signature defaults': "(a='5', b='  5', c='p', d='y=5')",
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
