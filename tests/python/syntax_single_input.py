"""compile(src, f, 'single') parses ONE statement, as CPython's interactive rule does.

Grail parsed single input as a module, so it accepted no statement at all,
and any number of them.  CPython's ``interactive: statement_newline`` rule
and Parser/pegen.c refuse both:

- no statement (empty, blank or comment-only input) is ``invalid syntax`` at
  the end of the input;
- a simple statement followed by anything but whitespace and comments is
  ``multiple statements found while compiling a single statement``, at the
  NEWLINE ending it, and the rest is never parsed;
- a compound statement must end the input: anything after it is ``invalid
  syntax`` at its first token, and so is a body on the header line that ends
  the input with no newline of its own, or an indented body left open by a
  last line that is only a comment.

ast.parse(src, mode='single') parses the same way, and each check compares
the two as well.  A generic def, class or type alias is one statement here,
though Grail rewrites its tokens into three.

Not checked here: a whitespace-only last line with no newline, which
CPython's tokenizer reads as indentation ('  ' is ``unexpected indent``),
has a fixture of its own (syntax_whitespace_last_line.py).  An error Grail's
tokenizer finds after the first statement, in text CPython never reads, is
another bug.

CONTROLS are the neighbouring paths, already right: exec mode with several
statements, single input that runs, and doctest, which compiles every
example in single mode.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import ast
import contextlib
import doctest
import io
import sys
import traceback

NO_STATEMENT = ['', '\n', '\n\n', '# c', '# c\n', '   \n']

SIMPLE = ['x', 'x\n', 'x\n\n\n', 'x  # c', 'x\n# c\n', 'x;', 'x; y', 'x; y\n', '\nx', '\n\nx\n',
          'x = 1 # c', 'x;\n# c\n', 'x\n\n# a\n# b\n   \n', 'global x\n', 'x\n# c', 'x\n  ',
          'x\r\n', 'x\n\x0c', 'x = (1,\n 2)', 'x = """a\nb"""\n', 'type A[T] = int', 'type A[T] = int\n']

MULTIPLE = ['x\ny', 'x\ny\n', 'x = 1\n\ny = 2\n', 'pass\npass', 'x = (1,\n 2)\ny', 'x = """a\nb"""\ny\n',
            'x  # c\ny', 'x = 1 # c\ny', 'x = 1  #\ny', 'x # c # d\ny', 'x = """a\n# b""" # c\ny',
            'x\n  y\n', '\u00e9 = 1\ny', 'x\n\x0cy', 'x = [\n1,\n2]\ny\n', 'match = 1\nx',
            'x = 1; y = 2; z\nw', 'del x\ny', 'import os\nos', 'type A[T] = int\nx']

COMPOUND_OK = ['def f(): pass\n', 'def f():\n  pass', 'def f():\n  pass\n', 'def f():\n  pass\n\n',
               'if x:\n  pass\nelse:\n  pass\n', '@d\ndef f(): pass\n', 'class C: pass\n', 'while x: pass\n',
               'try:\n  pass\nexcept:\n  pass', 'try:\n  pass\nexcept:\n  pass\n', 'if x:\n  pass\n# c\n',
               'if x:\n  pass\n  \n', 'if x:\n  if y:\n    pass\n', 'if x:\n  if y:\n    pass',
               'match x:\n case 1: pass\n', 'match x:\n case 1: pass', 'if x: pass\nelse: pass\n',
               'async def f(): pass\n', 'async def f():\n  pass', '@d\nclass C: pass\n',
               'while x:\n  pass\nelse:\n  pass', 'if x:\n  pass\n\n\n', 'if x:\n\tpass\n',
               'if x:\n  if y: pass', 'class C:\n  def f(self): pass\n  x = 1', 'if x: pass\n# c',
               'if x:\n  pass\n\x0c', 'if x:\n  pass\n\n', 'class C[T]: pass\n',
               'def f[T](): pass\n']

COMPOUND_REFUSED = ['def f(): pass', '@d\ndef f(): pass', 'class C: pass', 'for i in r: pass', 'with a: pass',
                    'async def f(): pass', 'if x: pass\nelif y: pass', 'try: pass\nfinally: pass',
                    'for x in y: pass\nelse: pass', 'def f[T](): pass',
                    'if x:\n  pass\nx', 'if x:\n  pass\nx\n', 'if x: pass\nx\n', 'def f(): pass\ndef g(): pass\n',
                    'match x:\n case 1: pass\nx', 'with a: pass\nx', '\n\nif x:\n  pass\n\nx\n',
                    'if x:\n  pass\n# c\ny', 'class C:\n  def f(self): pass\nx = 1', 'if x: pass\n  y\n',
                    'if x:\n  pass\n  # c', 'if x:\n  pass\n# c', 'if x:\n  pass\n\n# c', 'def f():\n  pass\n# c',
                    'if x:\n  pass\n    # c', 'if x:\n  if y:\n    pass\n  # c', 'class C:\n  x = 1\n  # c',
                    'if x:\n  pass\n# c\n# d', 'if x:\n  pass\n  \n# d', 'try:\n  pass\nexcept:\n  pass\n# c']

OTHER_ERRORS = ['  x', '  x\n', '1 +', 'x\\\n']


def outcome(fn):
    try:
        fn()
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.text, e.end_lineno, e.end_offset)
    return 'ok'


def single(src):
    c = outcome(lambda: compile(src, '<fixture>', 'single'))
    p = outcome(lambda: ast.parse(src, mode='single'))
    return c if c == p else ('compile and ast.parse differ', c, p)


def shown(code, ns):
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        exec(code, ns)
    return buf.getvalue()


def rendered(src):
    try:
        compile(src, '<fixture>', 'single')
    except SyntaxError as e:
        return ''.join(traceback.format_exception_only(e))
    return 'ok'


DOCTEST = '''
>>> def f(n):
...     return n * 2
>>> f(21)
42
>>> for i in range(2):
...     i
0
1
>>> x = 1; y = 2
>>> x + y
3
>>> class C:
...     v = 5
...
>>> C.v
5
'''


def _results():
    out = {}
    for group, sources in (('no statement', NO_STATEMENT), ('simple', SIMPLE),
                           ('multiple', MULTIPLE), ('compound', COMPOUND_OK),
                           ('compound refused', COMPOUND_REFUSED), ('other', OTHER_ERRORS)):
        for src in sources:
            out['%s: %r' % (group, src)] = single(src)
    out['rendered: multiple'] = rendered('x = 1\ny = 2\n')
    out['rendered: multiple after a comment'] = rendered('x = 1  # c\ny\n')
    out['rendered: compound then more'] = rendered('if x: pass\nx\n')
    # it runs
    ns = {}
    out['runs: an expression shows its value'] = shown(compile('6 * 7', '<fixture>', 'single'), ns)
    out['runs: an assignment binds'] = (shown(compile('a = 3; b = 4', '<fixture>', 'single'), ns), ns['a'], ns['b'])
    out['runs: an indented body'] = shown(compile('for i in range(3):\n  i\n', '<fixture>', 'single'), ns)
    out['runs: a def'] = (shown(compile('def g():\n  return 9\n', '<fixture>', 'single'), ns), ns['g']())
    out['runs: a generic class'] = (shown(compile('class K[T]: pass\n', '<fixture>', 'single'), ns),
                                    [p.__name__ for p in ns['K'].__type_params__])
    out['runs: a generic def'] = (shown(compile('def h[T](v: T): return v\n', '<fixture>', 'single'), ns),
                                  ns['h'](8), [p.__name__ for p in ns['h'].__type_params__])
    out['runs: a generic type alias'] = (shown(compile('type L[T] = list[T]', '<fixture>', 'single'), ns),
                                         ns['L'].__name__, [p.__name__ for p in ns['L'].__type_params__])
    out['runs: a generic type alias and more on its line'] = (
        shown(compile('type M[T] = set[T]; z = 3; z', '<fixture>', 'single'), ns), ns['M'].__name__, ns['z'])
    # controls
    out['control: exec takes several statements'] = outcome(lambda: compile('x = 1\ny = 2', '<fixture>', 'exec'))
    out['control: exec takes none'] = outcome(lambda: compile('', '<fixture>', 'exec'))
    out['control: exec takes a def with no newline'] = outcome(lambda: compile('def f(): pass', '<fixture>', 'exec'))
    out['control: eval takes one expression'] = outcome(lambda: compile('x\n', '<fixture>', 'eval'))
    out['control: eval refuses two'] = outcome(lambda: compile('x\ny', '<fixture>', 'eval'))
    parser = doctest.DocTestParser()
    test = parser.get_doctest(DOCTEST, {}, 'fixture', '<fixture>', 0)
    runner = doctest.DocTestRunner(verbose=False)
    with contextlib.redirect_stdout(io.StringIO()):
        res = runner.run(test)
    out['control: doctest'] = (res.failed, res.attempted)
    return out


EXPECTED = {
    "no statement: ''": ('SyntaxError', 'invalid syntax', 0, 0, '', 0, 0),
    "no statement: '\\n'": ('SyntaxError', 'invalid syntax', 1, 0, '\n', 1, 0),
    "no statement: '\\n\\n'": ('SyntaxError', 'invalid syntax', 2, 0, '\n', 2, 0),
    "no statement: '# c'": ('SyntaxError', 'invalid syntax', 1, 0, '# c', 1, 0),
    "no statement: '# c\\n'": ('SyntaxError', 'invalid syntax', 1, 0, '# c\n', 1, 0),
    "no statement: '   \\n'": ('SyntaxError', 'invalid syntax', 1, 0, '   \n', 1, 0),
    "simple: 'x'": 'ok',
    "simple: 'x\\n'": 'ok',
    "simple: 'x\\n\\n\\n'": 'ok',
    "simple: 'x  # c'": 'ok',
    "simple: 'x\\n# c\\n'": 'ok',
    "simple: 'x;'": 'ok',
    "simple: 'x; y'": 'ok',
    "simple: 'x; y\\n'": 'ok',
    "simple: '\\nx'": 'ok',
    "simple: '\\n\\nx\\n'": 'ok',
    "simple: 'x = 1 # c'": 'ok',
    "simple: 'x;\\n# c\\n'": 'ok',
    "simple: 'x\\n\\n# a\\n# b\\n   \\n'": 'ok',
    "simple: 'global x\\n'": 'ok',
    "simple: 'x\\n# c'": 'ok',
    "simple: 'x\\n  '": 'ok',
    "simple: 'x\\r\\n'": 'ok',
    "simple: 'x\\n\\x0c'": 'ok',
    "simple: 'x = (1,\\n 2)'": 'ok',
    'simple: \'x = """a\\nb"""\\n\'': 'ok',
    "simple: 'type A[T] = int'": 'ok',
    "simple: 'type A[T] = int\\n'": 'ok',
    "multiple: 'x\\ny'": ('SyntaxError', 'multiple statements found while compiling a single statement', 1, 2, 'x\n', 1, 3),
    "multiple: 'x\\ny\\n'": ('SyntaxError', 'multiple statements found while compiling a single statement', 1, 2, 'x\n', 1, 3),
    "multiple: 'x = 1\\n\\ny = 2\\n'": ('SyntaxError', 'multiple statements found while compiling a single statement', 1, 6, 'x = 1\n', 1, 7),
    "multiple: 'pass\\npass'": ('SyntaxError', 'multiple statements found while compiling a single statement', 1, 5, 'pass\n', 1, 6),
    "multiple: 'x = (1,\\n 2)\\ny'": ('SyntaxError', 'multiple statements found while compiling a single statement', 2, 4, ' 2)\n', 2, 5),
    'multiple: \'x = """a\\nb"""\\ny\\n\'': ('SyntaxError', 'multiple statements found while compiling a single statement', 2, 5, 'b"""\n', 2, 6),
    "multiple: 'x  # c\\ny'": ('SyntaxError', 'multiple statements found while compiling a single statement', 1, 4, 'x  # c\n', 1, 8),
    "multiple: 'x = 1 # c\\ny'": ('SyntaxError', 'multiple statements found while compiling a single statement', 1, 7, 'x = 1 # c\n', 1, 11),
    "multiple: 'x = 1  #\\ny'": ('SyntaxError', 'multiple statements found while compiling a single statement', 1, 8, 'x = 1  #\n', 1, 10),
    "multiple: 'x # c # d\\ny'": ('SyntaxError', 'multiple statements found while compiling a single statement', 1, 3, 'x # c # d\n', 1, 11),
    'multiple: \'x = """a\\n# b""" # c\\ny\'': ('SyntaxError', 'multiple statements found while compiling a single statement', 2, 8, '# b""" # c\n', 2, 12),
    "multiple: 'x\\n  y\\n'": ('SyntaxError', 'multiple statements found while compiling a single statement', 1, 2, 'x\n', 1, 3),
    "multiple: 'é = 1\\ny'": ('SyntaxError', 'multiple statements found while compiling a single statement', 1, 6, 'é = 1\n', 1, 7),
    "multiple: 'x\\n\\x0cy'": ('SyntaxError', 'multiple statements found while compiling a single statement', 1, 2, 'x\n', 1, 3),
    "multiple: 'x = [\\n1,\\n2]\\ny\\n'": ('SyntaxError', 'multiple statements found while compiling a single statement', 3, 3, '2]\n', 3, 4),
    "multiple: 'match = 1\\nx'": ('SyntaxError', 'multiple statements found while compiling a single statement', 1, 10, 'match = 1\n', 1, 11),
    "multiple: 'x = 1; y = 2; z\\nw'": ('SyntaxError', 'multiple statements found while compiling a single statement', 1, 16, 'x = 1; y = 2; z\n', 1, 17),
    "multiple: 'del x\\ny'": ('SyntaxError', 'multiple statements found while compiling a single statement', 1, 6, 'del x\n', 1, 7),
    "multiple: 'import os\\nos'": ('SyntaxError', 'multiple statements found while compiling a single statement', 1, 10, 'import os\n', 1, 11),
    "multiple: 'type A[T] = int\\nx'": ('SyntaxError', 'multiple statements found while compiling a single statement', 1, 16, 'type A[T] = int\n', 1, 17),
    "compound: 'def f(): pass\\n'": 'ok',
    "compound: 'def f():\\n  pass'": 'ok',
    "compound: 'def f():\\n  pass\\n'": 'ok',
    "compound: 'def f():\\n  pass\\n\\n'": 'ok',
    "compound: 'if x:\\n  pass\\nelse:\\n  pass\\n'": 'ok',
    "compound: '@d\\ndef f(): pass\\n'": 'ok',
    "compound: 'class C: pass\\n'": 'ok',
    "compound: 'while x: pass\\n'": 'ok',
    "compound: 'try:\\n  pass\\nexcept:\\n  pass'": 'ok',
    "compound: 'try:\\n  pass\\nexcept:\\n  pass\\n'": 'ok',
    "compound: 'if x:\\n  pass\\n# c\\n'": 'ok',
    "compound: 'if x:\\n  pass\\n  \\n'": 'ok',
    "compound: 'if x:\\n  if y:\\n    pass\\n'": 'ok',
    "compound: 'if x:\\n  if y:\\n    pass'": 'ok',
    "compound: 'match x:\\n case 1: pass\\n'": 'ok',
    "compound: 'match x:\\n case 1: pass'": 'ok',
    "compound: 'if x: pass\\nelse: pass\\n'": 'ok',
    "compound: 'async def f(): pass\\n'": 'ok',
    "compound: 'async def f():\\n  pass'": 'ok',
    "compound: '@d\\nclass C: pass\\n'": 'ok',
    "compound: 'while x:\\n  pass\\nelse:\\n  pass'": 'ok',
    "compound: 'if x:\\n  pass\\n\\n\\n'": 'ok',
    "compound: 'if x:\\n\\tpass\\n'": 'ok',
    "compound: 'if x:\\n  if y: pass'": 'ok',
    "compound: 'class C:\\n  def f(self): pass\\n  x = 1'": 'ok',
    "compound: 'if x: pass\\n# c'": 'ok',
    "compound: 'if x:\\n  pass\\n\\x0c'": 'ok',
    "compound: 'if x:\\n  pass\\n\\n'": 'ok',
    "compound: 'class C[T]: pass\\n'": 'ok',
    "compound: 'def f[T](): pass\\n'": 'ok',
    "compound refused: 'def f(): pass'": ('SyntaxError', 'invalid syntax', 1, 0, 'def f(): pass', 1, 0),
    "compound refused: '@d\\ndef f(): pass'": ('SyntaxError', 'invalid syntax', 2, 0, 'def f(): pass', 2, 0),
    "compound refused: 'class C: pass'": ('SyntaxError', 'invalid syntax', 1, 0, 'class C: pass', 1, 0),
    "compound refused: 'for i in r: pass'": ('SyntaxError', 'invalid syntax', 1, 0, 'for i in r: pass', 1, 0),
    "compound refused: 'with a: pass'": ('SyntaxError', 'invalid syntax', 1, 0, 'with a: pass', 1, 0),
    "compound refused: 'async def f(): pass'": ('SyntaxError', 'invalid syntax', 1, 0, 'async def f(): pass', 1, 0),
    "compound refused: 'if x: pass\\nelif y: pass'": ('SyntaxError', 'invalid syntax', 2, 0, 'elif y: pass', 2, 0),
    "compound refused: 'try: pass\\nfinally: pass'": ('SyntaxError', 'invalid syntax', 2, 0, 'finally: pass', 2, 0),
    "compound refused: 'for x in y: pass\\nelse: pass'": ('SyntaxError', 'invalid syntax', 2, 0, 'else: pass', 2, 0),
    "compound refused: 'def f[T](): pass'": ('SyntaxError', 'invalid syntax', 1, 0, 'def f[T](): pass', 1, 0),
    "compound refused: 'if x:\\n  pass\\nx'": ('SyntaxError', 'invalid syntax', 3, 1, 'x', 3, 2),
    "compound refused: 'if x:\\n  pass\\nx\\n'": ('SyntaxError', 'invalid syntax', 3, 1, 'x\n', 3, 2),
    "compound refused: 'if x: pass\\nx\\n'": ('SyntaxError', 'invalid syntax', 2, 1, 'x\n', 2, 2),
    "compound refused: 'def f(): pass\\ndef g(): pass\\n'": ('SyntaxError', 'invalid syntax', 2, 1, 'def g(): pass\n', 2, 4),
    "compound refused: 'match x:\\n case 1: pass\\nx'": ('SyntaxError', 'invalid syntax', 3, 1, 'x', 3, 2),
    "compound refused: 'with a: pass\\nx'": ('SyntaxError', 'invalid syntax', 2, 1, 'x', 2, 2),
    "compound refused: '\\n\\nif x:\\n  pass\\n\\nx\\n'": ('SyntaxError', 'invalid syntax', 6, 1, 'x\n', 6, 2),
    "compound refused: 'if x:\\n  pass\\n# c\\ny'": ('SyntaxError', 'invalid syntax', 4, 1, 'y', 4, 2),
    "compound refused: 'class C:\\n  def f(self): pass\\nx = 1'": ('SyntaxError', 'invalid syntax', 3, 1, 'x = 1', 3, 2),
    "compound refused: 'if x: pass\\n  y\\n'": ('IndentationError', 'unexpected indent', 2, 2, '  y\n', 2, -1),
    "compound refused: 'if x:\\n  pass\\n  # c'": ('SyntaxError', 'invalid syntax', 3, 0, '  # c', 3, 0),
    "compound refused: 'if x:\\n  pass\\n# c'": ('SyntaxError', 'invalid syntax', 3, 0, '# c', 3, 0),
    "compound refused: 'if x:\\n  pass\\n\\n# c'": ('SyntaxError', 'invalid syntax', 4, 0, '# c', 4, 0),
    "compound refused: 'def f():\\n  pass\\n# c'": ('SyntaxError', 'invalid syntax', 3, 0, '# c', 3, 0),
    "compound refused: 'if x:\\n  pass\\n    # c'": ('SyntaxError', 'invalid syntax', 3, 0, '    # c', 3, 0),
    "compound refused: 'if x:\\n  if y:\\n    pass\\n  # c'": ('SyntaxError', 'invalid syntax', 4, 0, '  # c', 4, 0),
    "compound refused: 'class C:\\n  x = 1\\n  # c'": ('SyntaxError', 'invalid syntax', 3, 0, '  # c', 3, 0),
    "compound refused: 'if x:\\n  pass\\n# c\\n# d'": ('SyntaxError', 'invalid syntax', 4, 0, '# d', 4, 0),
    "compound refused: 'if x:\\n  pass\\n  \\n# d'": ('SyntaxError', 'invalid syntax', 4, 0, '# d', 4, 0),
    "compound refused: 'try:\\n  pass\\nexcept:\\n  pass\\n# c'": ('SyntaxError', 'invalid syntax', 5, 0, '# c', 5, 0),
    "other: '  x'": ('IndentationError', 'unexpected indent', 1, 2, '  x', 1, -1),
    "other: '  x\\n'": ('IndentationError', 'unexpected indent', 1, 2, '  x\n', 1, -1),
    "other: '1 +'": ('SyntaxError', 'invalid syntax', 1, 0, '1 +', 1, 0),
    "other: 'x\\\\\\n'": ('SyntaxError', 'unexpected EOF while parsing', 1, 3, 'x\\\n', 1, -1),
    'rendered: multiple': '  File "<fixture>", line 1\n    x = 1\n         ^\nSyntaxError: multiple statements found while compiling a single statement\n',
    'rendered: multiple after a comment': '  File "<fixture>", line 1\n    x = 1  # c\n           ^^^\nSyntaxError: multiple statements found while compiling a single statement\n',
    'rendered: compound then more': '  File "<fixture>", line 2\n    x\n    ^\nSyntaxError: invalid syntax\n',
    'runs: an expression shows its value': '42\n',
    'runs: an assignment binds': ('', 3, 4),
    'runs: an indented body': '0\n1\n2\n',
    'runs: a def': ('', 9),
    'runs: a generic class': ('', ['T']),
    'runs: a generic def': ('', 8, ['T']),
    'runs: a generic type alias': ('', 'L', ['T']),
    'runs: a generic type alias and more on its line': ('3\n', 'M', 3),
    'control: exec takes several statements': 'ok',
    'control: exec takes none': 'ok',
    'control: exec takes a def with no newline': 'ok',
    'control: eval takes one expression': 'ok',
    'control: eval refuses two': ('SyntaxError', 'invalid syntax', 2, 1, 'y', 2, 2),
    'control: doctest': (0, 7),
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
