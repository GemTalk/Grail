"""ast.parse(..., type_comments=True) reads ``# type:`` comments.

With type comments asked for (PyCF_TYPE_COMMENTS), CPython's lexer makes a
comment that begins ``# type:`` a token, and its grammar takes one in a few
places only: after an assignment's value, after the colon of a ``for``,
``with`` or ``def`` header, on a line of its own just inside a ``def``, and
after a def's parameter.  The node there gets it as ``type_comment``.
Anywhere else it is a SyntaxError.  ``# type: ignore`` goes to
Module.type_ignores instead.  Grail parsed none of it: every type_comment was
None and every misplaced comment was accepted.

Each check is the tree ``ast.parse`` answers (``ast.dump``), or the error it
raises with its location (lineno, offset, end_lineno, end_offset).

In 'single' mode a type comment is a token too, so the NEWLINE after one
starts at the newline, and that is where the error for a second statement
is placed; after an ordinary comment the NEWLINE starts at the comment.  A
type comment the statement has no place for is refused before that check.

One location is left out because Grail places it differently whether or not
there are type comments: an unclosed bracket, which Grail's tokenizer reports
before the parse begins.  An IndentationError at the end of the input
(``def f():`` and nothing after it) was left out too, until #2677 placed it
as CPython does; the last group checks it after a type comment.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import ast
import sys

SOURCES = [
    # where a type comment is taken
    "x = 1  # type: int\n",
    "x = y = 1  # type: int\n",
    "x = 1; y = 2  # type: int\n",
    "x = 1  # type: int  # type: str\n",
    "x = 1 # type:  int  \n",
    "x = 1  #type:int\n",
    "x = 1  # type:\n",
    "x = 1  # type: \u00e9\n",
    "for x in y:  # type: int\n    pass\n",
    "with a as b:  # type: int\n    pass\n",
    "with a:  # type: int\n  pass\n",
    "async def f():\n    async for x in y:  # type: int\n        pass\n"
    "    async with a as b:  # type: int\n        pass\n",
    "def f():  # type: () -> None\n    pass\n",
    "def f():\n    # type: () -> None\n    pass\n",
    "def f(a, b):\n    # type: (int, str) -> None\n    pass\n",
    "def f():\n\n    # type: () -> None\n\n    pass\n",
    "def f():\n    # plain\n    # type: () -> None\n    pass\n",
    "def f():\n    # type: () -> None\n    # plain\n    pass\n",
    "@d\ndef f():  # type: () -> None\n    pass\n",
    "def f():  # type: int\n    x = 1  # type: str\n    return x\n",
    "def f():  # type: () -> \u00e0\u00e7\u010d\u00e9\u00f1t\n    pass\n",
    "def f(a,  # type: int\n      b  # type: str\n):\n    pass\n",
    "def f(\n    a,\n    # type: int\n    b,\n):\n    pass\n",
    "def f(a,  # type: int\n      *args,  # type: str\n      **kw  # type: bytes\n):\n    pass\n",
    "def f(a, *, b  # type: int\n):\n    pass\n",
    "def f(a, # type: int\n):\n    pass\n",
    "def f(a=1,  # type: int\n b=2  # type: str\n): pass\n",
    "def f(**k  # type: int\n): pass\n",
    "class C:\n    def f(self,  # type: C\n          x  # type: int\n    ):\n"
    "        # type: (...) -> None\n        pass\n",
    # type: ignore
    "x = 1 # type: ignore\n",
    "x = 1  # type: int\n# type: ignore[x]\ny = 2  # type: ignore # foo\n",
    "x = 1  # type: ignored\n",
    "x = 1  # type: ignore_x\n",
    "x = 1  # type: ignore\u00e9\n",
    "x = 1\n#type:ignore\n",
    "x = 1  #type:ignore",
    "def f(a,  # type: ignore\n b): pass\n",
    "x = [1,  # type: ignore\n 2]\n",
    "def f():\n  # type: () -> None\n  pass\n# type: ignore\n",
    # where it is not
    "x = 1\n# type: int\n",
    "x: int = 1  # type: int\n",
    "x += 1  # type: int\n",
    "pass  # type: int\n",
    "f(a,  # type: int\n b)\n",
    "f(a  # type: int\n)\n",
    "x = [\n  1,  # type: int\n]\n",
    "x = (1,  # type: int\n 2)\n",
    "x = (1 +  # type: int\n 2)\n",
    "x = 1 +  # type: int\n2\n",
    "x = 1 if  # type: int\n y else 2\n",
    "class C:  # type: int\n    pass\n",
    "while x:  # type: int\n    pass\n",
    "try:  # type: int\n    pass\nexcept: pass\n",
    "if x:  # type: int\n    # type: str\n    pass\n",
    "if x  # type: int\n:\n  pass\n",
    "def f(): pass  # type: int\n",
    "def f():\n    pass\n    # type: int\n",
    "if 1:\n    x = 1\n    # type: int\n",
    "@d  # type: int\ndef f(): pass\n",
    "lambda a,  # type: int\n b: 0\n",
    "(lambda a,  # type: int\n b: 0)\n",
    "def f(a  # type: int\n, b):\n    pass\n",
    "def f(a  # type: int\n b): pass\n",
    "def f(a=1  # type: int\n, b=2): pass\n",
    "def f(*a  # type: int\n, b): pass\n",
    "def f(a, /,  # type: int\n b): pass\n",
    "def f(*,  # type: int\n b): pass\n",
    # a body that is not indented
    "for x in y:\n    # type: int\n    pass\n",
    "if x:\n    # type: int\n    pass\n",
    "for x in y:  # type: int\n    # type: str\n    pass\n",
    "for x in y:  # type: int\npass\n",
    "def f():  # type: () -> None\npass\n",
    "with a:  # type: int\npass\n",
    "def f():\n# type: () -> None\npass\n",
    "def f():\n    # type: () -> None\n    # type: () -> int\n    pass\n",
    "def f():\n    # type: () -> None\n    # type: () -> int\n    # type: () -> str\n    pass\n",
    "def f():  # type: () -> None\n    # type: () -> int\n    pass\n",
    "def f():  # type: () -> None\n    # type: () -> int\n    # type: () -> str\n    pass\n",
    "def f():  # type: () -> None\n    # type: () -> int\npass\n",
    # a body missing at the end of the input
    "def f():  # type: () -> None\n",
    "def f():  # type: () -> None",
    "for x in y:  # type: int\n",
    "for x in y:  # type: int",
    "with a:  # type: int\n",
    "def f():  # type: () -> None\n\n",
    "def f():  # type: () -> None\n# c\n",
    "def f():\n  # type: () -> None\n",
]


SINGLE = [
    "x = 1  # type: int\ny = 2\n",
    "x = 1  # type: ignore\ny = 2\n",
    "x = 1  # type: ignore[x]  \ny = 2\n",
    "x = 1  # type: int   \ny = 2\n",
    "x = 1  # hello\ny = 2\n",
    "x = 1 # type:int\ny\n",
    "import a  # type: ignore\ny\n",
    "x = 1  # type: int # more\ny\n",
    "x = 1  # type: int\n# c\ny\n",
    "pass  # type: int\ny\n",
    "f()  # type: int\ny\n",
    "pass  # type: int\n",
    "x = 1  # type: int\n",
    "x = 1  # type: int\n\n# c\n",
]


def single(source, flags):
    try:
        return ast.dump(compile(source, '<s>', 'single', flags | ast.PyCF_ONLY_AST))
    except SyntaxError as e:
        return '%s: %s %r' % (type(e).__name__, e.msg,
                              (e.lineno, e.offset, e.end_lineno, e.end_offset))


def parsed(source, **kw):
    try:
        return ast.dump(ast.parse(source, **kw))
    except SyntaxError as e:
        return '%s: %s %r' % (type(e).__name__, e.msg,
                              (e.lineno, e.offset, e.end_lineno, e.end_offset))


def call(fn):
    try:
        return fn()
    except SyntaxError as e:
        return '%s: %s %r' % (type(e).__name__, e.msg, (e.lineno, e.offset))


def _results():
    results = {}
    for i, src in enumerate(SOURCES):
        results['%02d %r' % (i, src)] = parsed(src, type_comments=True)
    # Without type comments they are comments, wherever they are.
    results['off: an assignment'] = parsed('x = 1  # type: int\n')
    results['off: misplaced'] = parsed('x = 1\n# type: int\n')
    results['off: an ignore'] = parsed('x = 1  # type: ignore\n')
    # compile() takes the flag without PyCF_ONLY_AST too: the parse is the same
    # and the code runs.
    results['compile: placed'] = call(lambda: exec(compile(
        'x = 1  # type: int\ndef f(a,  # type: int\n      ):\n    # type: (int) -> int\n'
        '    return a\nr = f(x)\n', '<s>', 'exec', ast.PyCF_TYPE_COMMENTS), {}) or 'ran')
    results['compile: misplaced'] = call(lambda: compile(
        'x = 1\n# type: int\n', '<s>', 'exec', ast.PyCF_TYPE_COMMENTS) and 'compiled')
    results['compile: misplaced, flag off'] = call(lambda: compile(
        'x = 1\n# type: int\n', '<s>', 'exec') and 'compiled')
    # Eval mode has no place for one.
    results['eval mode'] = parsed('x  # type: int\n', mode='eval', type_comments=True)
    results['eval mode, an ignore'] = parsed('x  # type: ignore\n', mode='eval', type_comments=True)
    # The tag of an ignore, and its line.
    tree = ast.parse('a = 1  # type: ignore[attr]\n\nb = 2\n# type: ignore\n', type_comments=True)
    results['ignore lines and tags'] = [(t.lineno, t.tag) for t in tree.type_ignores]
    results['ignore class'] = [type(t).__name__ for t in tree.type_ignores]
    # Single mode: a type comment is a token, so the NEWLINE after one starts
    # at the newline, and the error for text after the statement is placed
    # there; after an ordinary comment it starts at the comment.  A type
    # comment the statement has no place for is refused before that check.
    for src in SINGLE:
        results['single: %r' % src] = single(src, ast.PyCF_TYPE_COMMENTS)
    for src in SINGLE[:3]:
        results['single, flag off: %r' % src] = single(src, 0)
    return results


EXPECTED = {
    "00 'x = 1  # type: int\\n'": "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1), type_comment='int')])",
    "01 'x = y = 1  # type: int\\n'": "Module(body=[Assign(targets=[Name(id='x', ctx=Store()), Name(id='y', ctx=Store())], value=Constant(value=1), type_comment='int')])",
    "02 'x = 1; y = 2  # type: int\\n'": "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1)), Assign(targets=[Name(id='y', ctx=Store())], value=Constant(value=2), type_comment='int')])",
    "03 'x = 1  # type: int  # type: str\\n'": "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1), type_comment='int  # type: str')])",
    "04 'x = 1 # type:  int  \\n'": "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1), type_comment='int  ')])",
    "05 'x = 1  #type:int\\n'": "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1), type_comment='int')])",
    "06 'x = 1  # type:\\n'": "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1), type_comment='')])",
    "07 'x = 1  # type: é\\n'": "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1), type_comment='é')])",
    "08 'for x in y:  # type: int\\n    pass\\n'": "Module(body=[For(target=Name(id='x', ctx=Store()), iter=Name(id='y', ctx=Load()), body=[Pass()], type_comment='int')])",
    "09 'with a as b:  # type: int\\n    pass\\n'": "Module(body=[With(items=[withitem(context_expr=Name(id='a', ctx=Load()), optional_vars=Name(id='b', ctx=Store()))], body=[Pass()], type_comment='int')])",
    "10 'with a:  # type: int\\n  pass\\n'": "Module(body=[With(items=[withitem(context_expr=Name(id='a', ctx=Load()))], body=[Pass()], type_comment='int')])",
    "11 'async def f():\\n    async for x in y:  # type: int\\n        pass\\n    async with a as b:  # type: int\\n        pass\\n'": "Module(body=[AsyncFunctionDef(name='f', args=arguments(), body=[AsyncFor(target=Name(id='x', ctx=Store()), iter=Name(id='y', ctx=Load()), body=[Pass()], type_comment='int'), AsyncWith(items=[withitem(context_expr=Name(id='a', ctx=Load()), optional_vars=Name(id='b', ctx=Store()))], body=[Pass()], type_comment='int')])])",
    "12 'def f():  # type: () -> None\\n    pass\\n'": "Module(body=[FunctionDef(name='f', args=arguments(), body=[Pass()], type_comment='() -> None')])",
    "13 'def f():\\n    # type: () -> None\\n    pass\\n'": "Module(body=[FunctionDef(name='f', args=arguments(), body=[Pass()], type_comment='() -> None')])",
    "14 'def f(a, b):\\n    # type: (int, str) -> None\\n    pass\\n'": "Module(body=[FunctionDef(name='f', args=arguments(args=[arg(arg='a'), arg(arg='b')]), body=[Pass()], type_comment='(int, str) -> None')])",
    "15 'def f():\\n\\n    # type: () -> None\\n\\n    pass\\n'": "Module(body=[FunctionDef(name='f', args=arguments(), body=[Pass()], type_comment='() -> None')])",
    "16 'def f():\\n    # plain\\n    # type: () -> None\\n    pass\\n'": "Module(body=[FunctionDef(name='f', args=arguments(), body=[Pass()], type_comment='() -> None')])",
    "17 'def f():\\n    # type: () -> None\\n    # plain\\n    pass\\n'": "Module(body=[FunctionDef(name='f', args=arguments(), body=[Pass()], type_comment='() -> None')])",
    "18 '@d\\ndef f():  # type: () -> None\\n    pass\\n'": "Module(body=[FunctionDef(name='f', args=arguments(), body=[Pass()], decorator_list=[Name(id='d', ctx=Load())], type_comment='() -> None')])",
    "19 'def f():  # type: int\\n    x = 1  # type: str\\n    return x\\n'": "Module(body=[FunctionDef(name='f', args=arguments(), body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1), type_comment='str'), Return(value=Name(id='x', ctx=Load()))], type_comment='int')])",
    "20 'def f():  # type: () -> àçčéñt\\n    pass\\n'": "Module(body=[FunctionDef(name='f', args=arguments(), body=[Pass()], type_comment='() -> àçčéñt')])",
    "21 'def f(a,  # type: int\\n      b  # type: str\\n):\\n    pass\\n'": "Module(body=[FunctionDef(name='f', args=arguments(args=[arg(arg='a', type_comment='int'), arg(arg='b', type_comment='str')]), body=[Pass()])])",
    "22 'def f(\\n    a,\\n    # type: int\\n    b,\\n):\\n    pass\\n'": "Module(body=[FunctionDef(name='f', args=arguments(args=[arg(arg='a', type_comment='int'), arg(arg='b')]), body=[Pass()])])",
    "23 'def f(a,  # type: int\\n      *args,  # type: str\\n      **kw  # type: bytes\\n):\\n    pass\\n'": "Module(body=[FunctionDef(name='f', args=arguments(args=[arg(arg='a', type_comment='int')], vararg=arg(arg='args', type_comment='str'), kwarg=arg(arg='kw', type_comment='bytes')), body=[Pass()])])",
    "24 'def f(a, *, b  # type: int\\n):\\n    pass\\n'": "Module(body=[FunctionDef(name='f', args=arguments(args=[arg(arg='a')], kwonlyargs=[arg(arg='b', type_comment='int')], kw_defaults=[None]), body=[Pass()])])",
    "25 'def f(a, # type: int\\n):\\n    pass\\n'": "Module(body=[FunctionDef(name='f', args=arguments(args=[arg(arg='a', type_comment='int')]), body=[Pass()])])",
    "26 'def f(a=1,  # type: int\\n b=2  # type: str\\n): pass\\n'": "Module(body=[FunctionDef(name='f', args=arguments(args=[arg(arg='a', type_comment='int'), arg(arg='b', type_comment='str')], defaults=[Constant(value=1), Constant(value=2)]), body=[Pass()])])",
    "27 'def f(**k  # type: int\\n): pass\\n'": "Module(body=[FunctionDef(name='f', args=arguments(kwarg=arg(arg='k', type_comment='int')), body=[Pass()])])",
    "28 'class C:\\n    def f(self,  # type: C\\n          x  # type: int\\n    ):\\n        # type: (...) -> None\\n        pass\\n'": "Module(body=[ClassDef(name='C', body=[FunctionDef(name='f', args=arguments(args=[arg(arg='self', type_comment='C'), arg(arg='x', type_comment='int')]), body=[Pass()], type_comment='(...) -> None')])])",
    "29 'x = 1 # type: ignore\\n'": "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1))], type_ignores=[TypeIgnore(lineno=1, tag='')])",
    "30 'x = 1  # type: int\\n# type: ignore[x]\\ny = 2  # type: ignore # foo\\n'": "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1), type_comment='int'), Assign(targets=[Name(id='y', ctx=Store())], value=Constant(value=2))], type_ignores=[TypeIgnore(lineno=2, tag='[x]\\n'), TypeIgnore(lineno=3, tag=' # foo')])",
    "31 'x = 1  # type: ignored\\n'": "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1), type_comment='ignored')])",
    "32 'x = 1  # type: ignore_x\\n'": "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1))], type_ignores=[TypeIgnore(lineno=1, tag='_x')])",
    "33 'x = 1  # type: ignoreé\\n'": "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1), type_comment='ignoreé')])",
    "34 'x = 1\\n#type:ignore\\n'": "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1))], type_ignores=[TypeIgnore(lineno=2, tag='\\n')])",
    "35 'x = 1  #type:ignore'": "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1))], type_ignores=[TypeIgnore(lineno=1, tag='')])",
    "36 'def f(a,  # type: ignore\\n b): pass\\n'": "Module(body=[FunctionDef(name='f', args=arguments(args=[arg(arg='a'), arg(arg='b')]), body=[Pass()])], type_ignores=[TypeIgnore(lineno=1, tag='')])",
    "37 'x = [1,  # type: ignore\\n 2]\\n'": "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=List(elts=[Constant(value=1), Constant(value=2)], ctx=Load()))], type_ignores=[TypeIgnore(lineno=1, tag='')])",
    "38 'def f():\\n  # type: () -> None\\n  pass\\n# type: ignore\\n'": "Module(body=[FunctionDef(name='f', args=arguments(), body=[Pass()], type_comment='() -> None')], type_ignores=[TypeIgnore(lineno=4, tag='\\n')])",
    "39 'x = 1\\n# type: int\\n'": 'SyntaxError: invalid syntax (2, 9, 2, 12)',
    "40 'x: int = 1  # type: int\\n'": 'SyntaxError: invalid syntax (1, 21, 1, 24)',
    "41 'x += 1  # type: int\\n'": 'SyntaxError: invalid syntax (1, 17, 1, 20)',
    "42 'pass  # type: int\\n'": 'SyntaxError: invalid syntax (1, 15, 1, 18)',
    "43 'f(a,  # type: int\\n b)\\n'": 'SyntaxError: invalid syntax (1, 15, 1, 18)',
    "44 'f(a  # type: int\\n)\\n'": 'SyntaxError: invalid syntax (1, 14, 1, 17)',
    "45 'x = [\\n  1,  # type: int\\n]\\n'": 'SyntaxError: invalid syntax (2, 15, 2, 18)',
    "46 'x = (1,  # type: int\\n 2)\\n'": 'SyntaxError: invalid syntax (1, 18, 1, 21)',
    "47 'x = (1 +  # type: int\\n 2)\\n'": 'SyntaxError: invalid syntax (1, 19, 1, 22)',
    "48 'x = 1 +  # type: int\\n2\\n'": 'SyntaxError: invalid syntax (1, 18, 1, 21)',
    "49 'x = 1 if  # type: int\\n y else 2\\n'": 'SyntaxError: invalid syntax (1, 19, 1, 22)',
    "50 'class C:  # type: int\\n    pass\\n'": 'SyntaxError: invalid syntax (1, 19, 1, 22)',
    "51 'while x:  # type: int\\n    pass\\n'": 'SyntaxError: invalid syntax (1, 19, 1, 22)',
    "52 'try:  # type: int\\n    pass\\nexcept: pass\\n'": 'SyntaxError: invalid syntax (1, 15, 1, 18)',
    "53 'if x:  # type: int\\n    # type: str\\n    pass\\n'": 'SyntaxError: invalid syntax (1, 16, 1, 19)',
    "54 'if x  # type: int\\n:\\n  pass\\n'": 'SyntaxError: invalid syntax (1, 15, 1, 18)',
    "55 'def f(): pass  # type: int\\n'": 'SyntaxError: invalid syntax (1, 24, 1, 27)',
    "56 'def f():\\n    pass\\n    # type: int\\n'": 'SyntaxError: invalid syntax (3, 13, 3, 16)',
    "57 'if 1:\\n    x = 1\\n    # type: int\\n'": 'SyntaxError: invalid syntax (3, 13, 3, 16)',
    "58 '@d  # type: int\\ndef f(): pass\\n'": 'SyntaxError: invalid syntax (1, 13, 1, 16)',
    "59 'lambda a,  # type: int\\n b: 0\\n'": 'SyntaxError: invalid syntax (1, 20, 1, 23)',
    "60 '(lambda a,  # type: int\\n b: 0)\\n'": 'SyntaxError: invalid syntax (1, 21, 1, 24)',
    "61 'def f(a  # type: int\\n, b):\\n    pass\\n'": 'SyntaxError: invalid syntax (2, 1, 2, 2)',
    "62 'def f(a  # type: int\\n b): pass\\n'": 'SyntaxError: invalid syntax (2, 2, 2, 3)',
    "63 'def f(a=1  # type: int\\n, b=2): pass\\n'": 'SyntaxError: invalid syntax (2, 1, 2, 2)',
    "64 'def f(*a  # type: int\\n, b): pass\\n'": 'SyntaxError: invalid syntax (2, 1, 2, 2)',
    "65 'def f(a, /,  # type: int\\n b): pass\\n'": 'SyntaxError: invalid syntax (1, 22, 1, 25)',
    "66 'def f(*,  # type: int\\n b): pass\\n'": 'SyntaxError: bare * has associated type comment (1, 19, 1, 22)',
    "67 'for x in y:\\n    # type: int\\n    pass\\n'": "IndentationError: expected an indented block after 'for' statement on line 1 (2, 13, 2, 16)",
    "68 'if x:\\n    # type: int\\n    pass\\n'": "IndentationError: expected an indented block after 'if' statement on line 1 (2, 13, 2, 16)",
    "69 'for x in y:  # type: int\\n    # type: str\\n    pass\\n'": 'IndentationError: expected an indented block (2, 13, 2, 16)',
    "70 'for x in y:  # type: int\\npass\\n'": 'IndentationError: expected an indented block (2, 1, 2, 5)',
    "71 'def f():  # type: () -> None\\npass\\n'": 'IndentationError: expected an indented block (2, 1, 2, 5)',
    "72 'with a:  # type: int\\npass\\n'": 'IndentationError: expected an indented block (2, 1, 2, 5)',
    "73 'def f():\\n# type: () -> None\\npass\\n'": 'IndentationError: expected an indented block after function definition on line 1 (3, 1, 3, 5)',
    "74 'def f():\\n    # type: () -> None\\n    # type: () -> int\\n    pass\\n'": 'IndentationError: expected an indented block after function definition on line 1 (3, 13, 3, 22)',
    "75 'def f():\\n    # type: () -> None\\n    # type: () -> int\\n    # type: () -> str\\n    pass\\n'": 'IndentationError: expected an indented block after function definition on line 1 (3, 13, 3, 22)',
    "76 'def f():  # type: () -> None\\n    # type: () -> int\\n    pass\\n'": 'SyntaxError: Cannot have two type comments on def (3, 4, 3, -1)',
    "77 'def f():  # type: () -> None\\n    # type: () -> int\\n    # type: () -> str\\n    pass\\n'": 'IndentationError: expected an indented block (3, 13, 3, 22)',
    "78 'def f():  # type: () -> None\\n    # type: () -> int\\npass\\n'": 'IndentationError: expected an indented block (3, 1, 3, 5)',
    "79 'def f():  # type: () -> None\\n'": 'IndentationError: expected an indented block (1, 29, 1, -1)',
    "80 'def f():  # type: () -> None'": 'IndentationError: expected an indented block (1, 29, 1, -1)',
    "81 'for x in y:  # type: int\\n'": 'IndentationError: expected an indented block (1, 25, 1, -1)',
    "82 'for x in y:  # type: int'": 'IndentationError: expected an indented block (1, 25, 1, -1)',
    "83 'with a:  # type: int\\n'": 'IndentationError: expected an indented block (1, 21, 1, -1)',
    "84 'def f():  # type: () -> None\\n\\n'": 'IndentationError: expected an indented block (2, 1, 2, -1)',
    "85 'def f():  # type: () -> None\\n# c\\n'": 'IndentationError: expected an indented block (2, 4, 2, -1)',
    "86 'def f():\\n  # type: () -> None\\n'": 'IndentationError: expected an indented block after function definition on line 1 (2, 21, 2, -1)',
    'off: an assignment': "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1))])",
    'off: misplaced': "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1))])",
    'off: an ignore': "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1))])",
    'compile: placed': 'ran',
    'compile: misplaced': 'SyntaxError: invalid syntax (2, 9)',
    'compile: misplaced, flag off': 'compiled',
    'eval mode': 'SyntaxError: invalid syntax (1, 12, 1, 15)',
    'eval mode, an ignore': "Expression(body=Name(id='x', ctx=Load()))",
    'ignore lines and tags': [(1, '[attr]'), (4, '\n')],
    'ignore class': ['TypeIgnore', 'TypeIgnore'],
    "single: 'x = 1  # type: int\\ny = 2\\n'": 'SyntaxError: multiple statements found while compiling a single statement (1, 19, 1, 20)',
    "single: 'x = 1  # type: ignore\\ny = 2\\n'": 'SyntaxError: multiple statements found while compiling a single statement (1, 22, 1, 23)',
    "single: 'x = 1  # type: ignore[x]  \\ny = 2\\n'": 'SyntaxError: multiple statements found while compiling a single statement (1, 27, 1, 28)',
    "single: 'x = 1  # type: int   \\ny = 2\\n'": 'SyntaxError: multiple statements found while compiling a single statement (1, 22, 1, 23)',
    "single: 'x = 1  # hello\\ny = 2\\n'": 'SyntaxError: multiple statements found while compiling a single statement (1, 8, 1, 16)',
    "single: 'x = 1 # type:int\\ny\\n'": 'SyntaxError: multiple statements found while compiling a single statement (1, 17, 1, 18)',
    "single: 'import a  # type: ignore\\ny\\n'": 'SyntaxError: multiple statements found while compiling a single statement (1, 25, 1, 26)',
    "single: 'x = 1  # type: int # more\\ny\\n'": 'SyntaxError: multiple statements found while compiling a single statement (1, 26, 1, 27)',
    "single: 'x = 1  # type: int\\n# c\\ny\\n'": 'SyntaxError: multiple statements found while compiling a single statement (1, 19, 1, 20)',
    "single: 'pass  # type: int\\ny\\n'": 'SyntaxError: invalid syntax (1, 15, 1, 18)',
    "single: 'f()  # type: int\\ny\\n'": 'SyntaxError: invalid syntax (1, 14, 1, 17)',
    "single: 'pass  # type: int\\n'": 'SyntaxError: invalid syntax (1, 15, 1, 18)',
    "single: 'x = 1  # type: int\\n'": "Interactive(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1), type_comment='int')])",
    "single: 'x = 1  # type: int\\n\\n# c\\n'": "Interactive(body=[Assign(targets=[Name(id='x', ctx=Store())], value=Constant(value=1), type_comment='int')])",
    "single, flag off: 'x = 1  # type: int\\ny = 2\\n'": 'SyntaxError: multiple statements found while compiling a single statement (1, 8, 1, 20)',
    "single, flag off: 'x = 1  # type: ignore\\ny = 2\\n'": 'SyntaxError: multiple statements found while compiling a single statement (1, 8, 1, 23)',
    "single, flag off: 'x = 1  # type: ignore[x]  \\ny = 2\\n'": 'SyntaxError: multiple statements found while compiling a single statement (1, 8, 1, 28)',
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
