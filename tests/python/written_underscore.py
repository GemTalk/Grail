"""Text built from a name ``_`` says ``_``, as CPython's does.

Grail's parser renames the identifier ``_`` to ``___unused___`` (or a
numbered def's name) for the code it generates.  A NameAst keeps its source
spelling in ``writtenId`` for text built from the node, but the parser took
that spelling AFTER the rename, so:

- under ``from __future__ import annotations``, ``x: _`` was stored as
  ``'___unused___'`` (and ``list[_]`` as ``'list[___unused___]'``);
- the STRING format did the same;
- the compile-time messages that quote a name said ``'___unused___'``:
  ``assignment expression cannot rebind comprehension iteration variable``
  and ``annotated name ... can't be global``.

Each annotation source is used as a function's return and argument
annotation and as a module and a class variable's, and the four must agree.

Checked as CONTROLS, already right and kept that way: ``_`` as a variable,
a loop target, a def name and a comprehension target; the ast module's
Name ids; a private name's unmangled spelling in the same messages and in
PEP 563 text.

Not checked, each on a different path: FORWARDREF, the duplicate-argument
message and the NameError / UnboundLocalError messages, which still say
``___unused___`` (#2811); a keyword argument ``_`` (#2806).

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import annotationlib
import ast
import sys

TEMPLATE = """from __future__ import annotations
def f() -> {ann}: pass
def g(arg: {ann}): pass
var: {ann}
class C:
    attr: {ann}
"""

ANNOTATIONS = ['_', 'list[_]', '_.y', '_[0]', '_ | int', 'f(_)', '_ or _',
               'Callable[[_], _]', '-_', '(_, _)', "{_: '_'}", '__', '_x', 'x_']

COMPILE = [
    '[(_ := 2) for _ in range(2)]',
    '[[(_ := 2) for _ in range(2)] for y in range(2)]',
    '[x for _ in y for _ in z if (_ := 1)]',
    'def f():\n    global _\n    _: int',
    'class C:\n    global _\n    _: int',
    # controls: another name, and a private one inside a class
    '[(i := 2) for i in range(2)]',
    'class D:\n    def m(self):\n        [[(__x := 2) for _ in range(2)] for __x in range(2)]',
    'def f():\n    global __y\n    __y: int',
]


def pep563(src):
    ns = {}
    exec(TEMPLATE.format(ann=src), ns)
    texts = (ns['f'].__annotations__['return'], ns['g'].__annotations__['arg'],
             ns['__annotations__']['var'], ns['C'].__annotations__['attr'])
    return texts[0] if len(set(texts)) == 1 else texts


def compile_error(src):
    try:
        compile(src, 's', 'exec')
    except SyntaxError as e:
        return 'SyntaxError: %s' % e.msg
    return 'compiled'


def _results():
    out = {}
    for src in ANNOTATIONS:
        out['pep563 %r' % src] = pep563(src)

    def h(a: _, b: list[_], c: _.y, d: Callable[[_], _]): pass
    out['STRING format'] = annotationlib.get_annotations(
        h, format=annotationlib.Format.STRING)

    for src in COMPILE:
        out['compile %r' % src] = compile_error(src)

    ns = {}
    exec('from __future__ import annotations\nclass E:\n    __p: _\n    q: __p', ns)
    out['private name, PEP 563'] = ns['E'].__annotations__

    out['ast ids'] = [n.id for n in ast.walk(ast.parse('_ + x; _ = 1; [_ for _ in y]'))
                      if isinstance(n, ast.Name)]
    ns = {}
    exec('_ = 5\na = _\nfor _ in range(3): pass\nb = _\n'
         'def _(): return "def"\nc = _()\nd = [_ for _ in "ab"]', ns)
    out['_ still binds'] = [ns['a'], ns['b'], ns['c'], ns['d']]
    return out


EXPECTED = {
    "pep563 '_'": '_',
    "pep563 'list[_]'": 'list[_]',
    "pep563 '_.y'": '_.y',
    "pep563 '_[0]'": '_[0]',
    "pep563 '_ | int'": '_ | int',
    "pep563 'f(_)'": 'f(_)',
    "pep563 '_ or _'": '_ or _',
    "pep563 'Callable[[_], _]'": 'Callable[[_], _]',
    "pep563 '-_'": '-_',
    "pep563 '(_, _)'": '(_, _)',
    'pep563 "{_: \'_\'}"': "{_: '_'}",
    "pep563 '__'": '__',
    "pep563 '_x'": '_x',
    "pep563 'x_'": 'x_',
    'STRING format': {'a': '_', 'b': 'list[_]', 'c': '_.y', 'd': 'Callable[[_], _]'},
    "compile '[(_ := 2) for _ in range(2)]'": "SyntaxError: assignment expression cannot rebind comprehension iteration variable '_'",
    "compile '[[(_ := 2) for _ in range(2)] for y in range(2)]'": "SyntaxError: assignment expression cannot rebind comprehension iteration variable '_'",
    "compile '[x for _ in y for _ in z if (_ := 1)]'": "SyntaxError: assignment expression cannot rebind comprehension iteration variable '_'",
    "compile 'def f():\\n    global _\\n    _: int'": "SyntaxError: annotated name '_' can't be global",
    "compile 'class C:\\n    global _\\n    _: int'": "SyntaxError: annotated name '_' can't be global",
    "compile '[(i := 2) for i in range(2)]'": "SyntaxError: assignment expression cannot rebind comprehension iteration variable 'i'",
    "compile 'class D:\\n    def m(self):\\n        [[(__x := 2) for _ in range(2)] for __x in range(2)]'": "SyntaxError: assignment expression cannot rebind comprehension iteration variable '__x'",
    "compile 'def f():\\n    global __y\\n    __y: int'": "SyntaxError: annotated name '__y' can't be global",
    'private name, PEP 563': {'_E__p': '_', 'q': '__p'},
    'ast ids': ['_', '_', 'x', '_', '_', 'y'],
    '_ still binds': [5, 2, 'def', ['a', 'b']],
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
