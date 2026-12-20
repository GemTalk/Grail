"""A string literal written u'...' has Constant.kind 'u', as in CPython.

CPython's parser gives a string literal ``kind='u'`` when its token starts
with a lowercase u (_PyPegen_constant_from_string, Parser/action_helpers.c),
and a run of adjacent literals takes its first literal's kind
(_build_concatenated_unicode): ``u'a' 'b'`` is 'u', ``'a' u'b'`` and
``U'a'`` are not.  Grail gave every string ``kind=None``, so:

- ``ast.dump(ast.parse("u'a'"))`` lost ``kind='u'``, and ``ast.unparse``
  lost the prefix;
- under ``from __future__ import annotations``, which stores CPython's
  unparse of the annotation (Python/ast_unparse.c writes the kind before the
  repr), ``x: u'some_string'`` was stored as ``'some_string'``, not
  ``"u'some_string'"`` (test_future_stmt's test_annotations).

Each annotation source is used as a function's return and argument
annotation and as a module and a class variable's, and the four must agree.

Checked as CONTROLS, already right and kept that way: the STRING format and
inspect.signature's defaults, which show the value and so no prefix.

Not checked: a u-literal inside an f-string run (``u'a' f'{x}'``), whose
Constant parts CPython also marks 'u' and Grail does not.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import annotationlib
import ast
import inspect
import sys

EXPRESSIONS = ["u'a'", "U'a'", "u'a' 'b'", "'a' u'b'", "u'a' u'b'", "U'a' u'b'", "u''",
               "(u'a'\n 'b')", "u'''t'''", 'u"q"', "u'\\u00e9'", "[u'x', 'y', u\"z\"]",
               "x[u'k']", "{u'k': u'v'}", "f'{u\"a\"}'",
               # controls: no u prefix
               "'a'", "r'a'", "R'a'", "b'a'", "rb'a'", "f'a'"]

TEMPLATE = """from __future__ import annotations
def f() -> {ann}: pass
def g(arg: {ann}): pass
var: {ann}
class C:
    attr: {ann}
"""

ANNOTATIONS = ["u'some_string'", "u'a' 'b'", "'a' u'b'", "U'a'", "list[u'x']",
               "Annotated[int, u'doc']", "(u'a', 'b')", "{u'k': u'v'}", "u''", "'plain'"]


def pep563(src):
    ns = {}
    exec(TEMPLATE.format(ann=src), ns)
    texts = (ns['f'].__annotations__['return'], ns['g'].__annotations__['arg'],
             ns['__annotations__']['var'], ns['C'].__annotations__['attr'])
    return texts[0] if len(set(texts)) == 1 else texts


def _results():
    out = {}
    for src in EXPRESSIONS:
        tree = ast.parse(src, mode='eval')
        out['dump %r' % src] = ast.dump(tree.body)
        out['unparse %r' % src] = ast.unparse(tree)
    for src in ANNOTATIONS:
        out['pep563 %r' % src] = pep563(src)

    def h(x: u'a', y: list[u'b'], z: (u'c',)): pass
    out['STRING format'] = annotationlib.get_annotations(h, format=annotationlib.Format.STRING)

    def k(a=u'a', b=(u'b',), c=[u'c'], d={u'd': 1}): pass
    out['signature defaults'] = str(inspect.signature(k))
    return out


EXPECTED = {
    'dump "u\'a\'"': "Constant(value='a', kind='u')",
    'unparse "u\'a\'"': "u'a'",
    'dump "U\'a\'"': "Constant(value='a')",
    'unparse "U\'a\'"': "'a'",
    'dump "u\'a\' \'b\'"': "Constant(value='ab', kind='u')",
    'unparse "u\'a\' \'b\'"': "u'ab'",
    'dump "\'a\' u\'b\'"': "Constant(value='ab')",
    'unparse "\'a\' u\'b\'"': "'ab'",
    'dump "u\'a\' u\'b\'"': "Constant(value='ab', kind='u')",
    'unparse "u\'a\' u\'b\'"': "u'ab'",
    'dump "U\'a\' u\'b\'"': "Constant(value='ab')",
    'unparse "U\'a\' u\'b\'"': "'ab'",
    'dump "u\'\'"': "Constant(value='', kind='u')",
    'unparse "u\'\'"': "u''",
    'dump "(u\'a\'\\n \'b\')"': "Constant(value='ab', kind='u')",
    'unparse "(u\'a\'\\n \'b\')"': "u'ab'",
    'dump "u\'\'\'t\'\'\'"': "Constant(value='t', kind='u')",
    'unparse "u\'\'\'t\'\'\'"': "u't'",
    'dump \'u"q"\'': "Constant(value='q', kind='u')",
    'unparse \'u"q"\'': "u'q'",
    'dump "u\'\\\\u00e9\'"': "Constant(value='é', kind='u')",
    'unparse "u\'\\\\u00e9\'"': "u'é'",
    'dump \'[u\\\'x\\\', \\\'y\\\', u"z"]\'': "List(elts=[Constant(value='x', kind='u'), Constant(value='y'), Constant(value='z', kind='u')], ctx=Load())",
    'unparse \'[u\\\'x\\\', \\\'y\\\', u"z"]\'': "[u'x', 'y', u'z']",
    'dump "x[u\'k\']"': "Subscript(value=Name(id='x', ctx=Load()), slice=Constant(value='k', kind='u'), ctx=Load())",
    'unparse "x[u\'k\']"': "x[u'k']",
    'dump "{u\'k\': u\'v\'}"': "Dict(keys=[Constant(value='k', kind='u')], values=[Constant(value='v', kind='u')])",
    'unparse "{u\'k\': u\'v\'}"': "{u'k': u'v'}",
    'dump \'f\\\'{u"a"}\\\'\'': "JoinedStr(values=[FormattedValue(value=Constant(value='a', kind='u'), conversion=-1)])",
    'unparse \'f\\\'{u"a"}\\\'\'': 'f"{u\'a\'}"',
    'dump "\'a\'"': "Constant(value='a')",
    'unparse "\'a\'"': "'a'",
    'dump "r\'a\'"': "Constant(value='a')",
    'unparse "r\'a\'"': "'a'",
    'dump "R\'a\'"': "Constant(value='a')",
    'unparse "R\'a\'"': "'a'",
    'dump "b\'a\'"': "Constant(value=b'a')",
    'unparse "b\'a\'"': "b'a'",
    'dump "rb\'a\'"': "Constant(value=b'a')",
    'unparse "rb\'a\'"': "b'a'",
    'dump "f\'a\'"': "JoinedStr(values=[Constant(value='a')])",
    'unparse "f\'a\'"': "f'a'",
    'pep563 "u\'some_string\'"': "u'some_string'",
    'pep563 "u\'a\' \'b\'"': "u'ab'",
    'pep563 "\'a\' u\'b\'"': "'ab'",
    'pep563 "U\'a\'"': "'a'",
    'pep563 "list[u\'x\']"': "list[u'x']",
    'pep563 "Annotated[int, u\'doc\']"': "Annotated[int, u'doc']",
    'pep563 "(u\'a\', \'b\')"': "(u'a', 'b')",
    'pep563 "{u\'k\': u\'v\'}"': "{u'k': u'v'}",
    'pep563 "u\'\'"': "u''",
    'pep563 "\'plain\'"': "'plain'",
    'STRING format': {'x': 'a', 'y': "list['b']", 'z': "('c',)"},
    'signature defaults': "(a='a', b=('b',), c=['c'], d={'d': 1})",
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
