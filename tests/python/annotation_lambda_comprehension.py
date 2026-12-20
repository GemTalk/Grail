"""Lambdas and comprehensions in annotation text, as CPython writes them.

Under ``from __future__ import annotations`` an annotation is stored as
CPython's C unparser (Python/ast_unparse.c) writes it.  Grail's annotation
unparser (AbstractNode >> ___unparseOn___:prec:) had no branch for a lambda
or a comprehension and wrote the placeholder ``<annotation>`` for one, so
``x: lambda: None`` was stored as ``'<annotation>'`` (test_future_stmt's
test_annotations).

The C unparser's details, each checked here:

- ``lambda`` is followed by a space only before a POSITIONAL parameter, so
  ``lambda *a: a`` is stored as ``lambda*a: a`` (ast.unparse keeps the
  space);
- a lambda's body is at TEST, and the lambda is parenthesised anywhere
  tighter (a call, an attribute, an operand, a conditional's body);
- a lone generator argument keeps only its own parentheses,
  ``f(x for x in a)`` (ast.unparse writes ``f((x for x in a))``);
- a comprehension's target is at TUPLE (``for x, y in``), its iterable and
  conditions one level above TEST, so a conditional or a lambda there is
  parenthesised and an ``or`` is not.

Each annotation source is used as a function's return and argument
annotation and as a module and a class variable's, and the four must agree.

Checked as CONTROLS, already right and kept that way: ``ast.unparse``,
which is the vendored ast._Unparser, and inspect.signature's defaults.

Not checked: a comprehension target ``_``, which Grail's parser renames and
the unparser writes ``___unused___``; the STRING format and FORWARDREF,
where CPython evaluates a lambda or comprehension and Grail renders text
(#2802); an async comprehension, which CPython refuses in an annotation.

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
    # test_annotations' own lambdas
    'lambda: None', 'lambda arg: None', 'lambda a=True: a',
    'lambda a, b, c=True: a',
    "lambda a, b, c=True, *, d=1 << v2, e='str': a",
    "lambda a, b, c=True, *vararg, d, e='str', **kwargs: a + b",
    "lambda a, /, b, c=True, *vararg, d, e='str', **kwargs: a + b",
    'lambda x, /: x', 'lambda x=1, /: x', 'lambda x, /, y: x + y',
    'lambda x=1, /, y=2: x + y', 'lambda x, /, y=1: x + y',
    'lambda x, /, y=1, *, z=3: x + y + z', 'lambda x=1, /, y=2, *, z=3: x + y + z',
    'lambda x=1, /, y=2, *, z: x + y + z',
    'lambda x=1, y=2, z=3, /, w=4, *, l, l2: x + y + z + w + l + l2',
    'lambda x=1, y=2, z=3, /, w=4, *, l, l2, **kwargs: x + y + z + w + l + l2',
    'lambda x, /, y=1, *, z: x + y + z', 'lambda x: lambda y: x + y',
    # no positional parameter: no space after ``lambda''
    'lambda *a: a', 'lambda *, a: a', 'lambda **k: k', 'lambda *a, b=1, **c: 0',
    'lambda *, a=1, b: 0',
    # a lambda among other expressions
    '(lambda: 0)()', '(lambda: 0).x', 'a + (lambda: 0)', '-(lambda: 0)',
    'lambda: (a, b)', 'lambda: a if b else c', '(lambda: a) if b else c',
    'a if (lambda: b) else c', 'lambda x=(lambda: 0): x', 'list[lambda: 0]',
    'f(lambda: 0, key=lambda x: x)', '[lambda: x for x in a]',
    '[(lambda: x) for x in a]', 'lambda: (yield_)', 'lambda: (a := 1)',
    # test_annotations' own comprehensions (no ``_'' target)
    '{i for i in (1, 2, 3)}', '{i ** 2 for i in (1, 2, 3)}',
    '{i ** 2 + j for i in (1, 2, 3) for j in (1, 2, 3)}',
    '[i for i in (1, 2, 3)]', '[i ** 2 for i in (1, 2, 3)]',
    '[i ** 2 + j for i in (1, 2, 3) for j in (1, 2, 3)]',
    '(i for i in (1, 2, 3))', '(i ** 2 for i in (1, 2, 3))',
    '(i ** 2 + j for i in (1, 2, 3) for j in (1, 2, 3))',
    '{i: 0 for i in (1, 2, 3)}', "{i: j for i, j in ((1, 'a'), (2, 'b'), (3, 'c'))}",
    '[(x, y) for x, y in (a, b)]', '[(x,) for x, in (a,)]',
    '[x for x in (a if b else c)]', '[x for x in a if (b if c else d)]',
    'slice[(x for x in a)]', 'f(x for x in a)', 'f(1, (x for x in a))',
    'f((x for x in a), 2)',
    # comprehension clauses and their precedence
    '[x for x in a if b if c]', '[x for x in a for y in b if c]',
    '[x for x in a or b]', '[x for x in a if b or c]', '[x for x in (lambda: y)]',
    '[x for x in a if not b]', '[x for (x, y) in a]', '[x for [x, y] in a]',
    '[x for *x, y in a]', '[x for x in [y for y in z]]', '[[y for y in x] for x in a]',
    '{x: y for x, y in a.items() if x}', '{(x, y) for x in a for y in b}',
    # generators as call arguments
    'f((x for x in a))', 'f(x for x in a)(y)', 'f(*(x for x in a))',
    'f(a=(x for x in b))', '(x for x in a).y', 'g[x](y for y in z)',
]

UNPARSE = ['lambda *a: a', 'lambda x, /, y=1, *, z: x', 'f(x for x in a)',
           '[x for x in (a if b else c)]', '{k: v for k, v in a}']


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

    def k(a=[i for i in (1, 2)], b={i: -i for i in (3,)}, c={i for i in ()} or None,
          d=(lambda: 4)()): pass
    out['signature defaults'] = str(inspect.signature(k))
    return out


EXPECTED = {
    "pep563 'lambda: None'": 'lambda: None',
    "pep563 'lambda arg: None'": 'lambda arg: None',
    "pep563 'lambda a=True: a'": 'lambda a=True: a',
    "pep563 'lambda a, b, c=True: a'": 'lambda a, b, c=True: a',
    'pep563 "lambda a, b, c=True, *, d=1 << v2, e=\'str\': a"': "lambda a, b, c=True, *, d=1 << v2, e='str': a",
    'pep563 "lambda a, b, c=True, *vararg, d, e=\'str\', **kwargs: a + b"': "lambda a, b, c=True, *vararg, d, e='str', **kwargs: a + b",
    'pep563 "lambda a, /, b, c=True, *vararg, d, e=\'str\', **kwargs: a + b"': "lambda a, /, b, c=True, *vararg, d, e='str', **kwargs: a + b",
    "pep563 'lambda x, /: x'": 'lambda x, /: x',
    "pep563 'lambda x=1, /: x'": 'lambda x=1, /: x',
    "pep563 'lambda x, /, y: x + y'": 'lambda x, /, y: x + y',
    "pep563 'lambda x=1, /, y=2: x + y'": 'lambda x=1, /, y=2: x + y',
    "pep563 'lambda x, /, y=1: x + y'": 'lambda x, /, y=1: x + y',
    "pep563 'lambda x, /, y=1, *, z=3: x + y + z'": 'lambda x, /, y=1, *, z=3: x + y + z',
    "pep563 'lambda x=1, /, y=2, *, z=3: x + y + z'": 'lambda x=1, /, y=2, *, z=3: x + y + z',
    "pep563 'lambda x=1, /, y=2, *, z: x + y + z'": 'lambda x=1, /, y=2, *, z: x + y + z',
    "pep563 'lambda x=1, y=2, z=3, /, w=4, *, l, l2: x + y + z + w + l + l2'": 'lambda x=1, y=2, z=3, /, w=4, *, l, l2: x + y + z + w + l + l2',
    "pep563 'lambda x=1, y=2, z=3, /, w=4, *, l, l2, **kwargs: x + y + z + w + l + l2'": 'lambda x=1, y=2, z=3, /, w=4, *, l, l2, **kwargs: x + y + z + w + l + l2',
    "pep563 'lambda x, /, y=1, *, z: x + y + z'": 'lambda x, /, y=1, *, z: x + y + z',
    "pep563 'lambda x: lambda y: x + y'": 'lambda x: lambda y: x + y',
    "pep563 'lambda *a: a'": 'lambda*a: a',
    "pep563 'lambda *, a: a'": 'lambda*, a: a',
    "pep563 'lambda **k: k'": 'lambda**k: k',
    "pep563 'lambda *a, b=1, **c: 0'": 'lambda*a, b=1, **c: 0',
    "pep563 'lambda *, a=1, b: 0'": 'lambda*, a=1, b: 0',
    "pep563 '(lambda: 0)()'": '(lambda: 0)()',
    "pep563 '(lambda: 0).x'": '(lambda: 0).x',
    "pep563 'a + (lambda: 0)'": 'a + (lambda: 0)',
    "pep563 '-(lambda: 0)'": '-(lambda: 0)',
    "pep563 'lambda: (a, b)'": 'lambda: (a, b)',
    "pep563 'lambda: a if b else c'": 'lambda: a if b else c',
    "pep563 '(lambda: a) if b else c'": '(lambda: a) if b else c',
    "pep563 'a if (lambda: b) else c'": 'a if (lambda: b) else c',
    "pep563 'lambda x=(lambda: 0): x'": 'lambda x=lambda: 0: x',
    "pep563 'list[lambda: 0]'": 'list[lambda: 0]',
    "pep563 'f(lambda: 0, key=lambda x: x)'": 'f(lambda: 0, key=lambda x: x)',
    "pep563 '[lambda: x for x in a]'": '[lambda: x for x in a]',
    "pep563 '[(lambda: x) for x in a]'": '[lambda: x for x in a]',
    "pep563 'lambda: (yield_)'": 'lambda: yield_',
    "pep563 'lambda: (a := 1)'": 'lambda: (a := 1)',
    "pep563 '{i for i in (1, 2, 3)}'": '{i for i in (1, 2, 3)}',
    "pep563 '{i ** 2 for i in (1, 2, 3)}'": '{i ** 2 for i in (1, 2, 3)}',
    "pep563 '{i ** 2 + j for i in (1, 2, 3) for j in (1, 2, 3)}'": '{i ** 2 + j for i in (1, 2, 3) for j in (1, 2, 3)}',
    "pep563 '[i for i in (1, 2, 3)]'": '[i for i in (1, 2, 3)]',
    "pep563 '[i ** 2 for i in (1, 2, 3)]'": '[i ** 2 for i in (1, 2, 3)]',
    "pep563 '[i ** 2 + j for i in (1, 2, 3) for j in (1, 2, 3)]'": '[i ** 2 + j for i in (1, 2, 3) for j in (1, 2, 3)]',
    "pep563 '(i for i in (1, 2, 3))'": '(i for i in (1, 2, 3))',
    "pep563 '(i ** 2 for i in (1, 2, 3))'": '(i ** 2 for i in (1, 2, 3))',
    "pep563 '(i ** 2 + j for i in (1, 2, 3) for j in (1, 2, 3))'": '(i ** 2 + j for i in (1, 2, 3) for j in (1, 2, 3))',
    "pep563 '{i: 0 for i in (1, 2, 3)}'": '{i: 0 for i in (1, 2, 3)}',
    'pep563 "{i: j for i, j in ((1, \'a\'), (2, \'b\'), (3, \'c\'))}"': "{i: j for i, j in ((1, 'a'), (2, 'b'), (3, 'c'))}",
    "pep563 '[(x, y) for x, y in (a, b)]'": '[(x, y) for x, y in (a, b)]',
    "pep563 '[(x,) for x, in (a,)]'": '[(x,) for x, in (a,)]',
    "pep563 '[x for x in (a if b else c)]'": '[x for x in (a if b else c)]',
    "pep563 '[x for x in a if (b if c else d)]'": '[x for x in a if (b if c else d)]',
    "pep563 'slice[(x for x in a)]'": 'slice[(x for x in a)]',
    "pep563 'f(x for x in a)'": 'f(x for x in a)',
    "pep563 'f(1, (x for x in a))'": 'f(1, (x for x in a))',
    "pep563 'f((x for x in a), 2)'": 'f((x for x in a), 2)',
    "pep563 '[x for x in a if b if c]'": '[x for x in a if b if c]',
    "pep563 '[x for x in a for y in b if c]'": '[x for x in a for y in b if c]',
    "pep563 '[x for x in a or b]'": '[x for x in a or b]',
    "pep563 '[x for x in a if b or c]'": '[x for x in a if b or c]',
    "pep563 '[x for x in (lambda: y)]'": '[x for x in (lambda: y)]',
    "pep563 '[x for x in a if not b]'": '[x for x in a if not b]',
    "pep563 '[x for (x, y) in a]'": '[x for x, y in a]',
    "pep563 '[x for [x, y] in a]'": '[x for [x, y] in a]',
    "pep563 '[x for *x, y in a]'": '[x for *x, y in a]',
    "pep563 '[x for x in [y for y in z]]'": '[x for x in [y for y in z]]',
    "pep563 '[[y for y in x] for x in a]'": '[[y for y in x] for x in a]',
    "pep563 '{x: y for x, y in a.items() if x}'": '{x: y for x, y in a.items() if x}',
    "pep563 '{(x, y) for x in a for y in b}'": '{(x, y) for x in a for y in b}',
    "pep563 'f((x for x in a))'": 'f(x for x in a)',
    "pep563 'f(x for x in a)(y)'": 'f(x for x in a)(y)',
    "pep563 'f(*(x for x in a))'": 'f(*(x for x in a))',
    "pep563 'f(a=(x for x in b))'": 'f(a=(x for x in b))',
    "pep563 '(x for x in a).y'": '(x for x in a).y',
    "pep563 'g[x](y for y in z)'": 'g[x](y for y in z)',
    "ast.unparse 'lambda *a: a'": 'lambda *a: a',
    "ast.unparse 'lambda x, /, y=1, *, z: x'": 'lambda x, /, y=1, *, z: x',
    "ast.unparse 'f(x for x in a)'": 'f((x for x in a))',
    "ast.unparse '[x for x in (a if b else c)]'": '[x for x in (a if b else c)]',
    "ast.unparse '{k: v for k, v in a}'": '{k: v for k, v in a}',
    'signature defaults': '(a=[1, 2], b={3: -3}, c=None, d=4)',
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
