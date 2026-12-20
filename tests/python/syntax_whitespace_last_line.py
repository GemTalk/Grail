"""A last line of only whitespace, with no newline, is indented.

CPython's lexer reads a line as blank only when a newline or a ``#``
follows its indentation (Parser/lexer/lexer.c).  The end of the input is
neither, so a last line of spaces, tabs and form feeds is compared with the
open blocks like any other line:

- deeper than the innermost block, it is an INDENT, and so ``unexpected
  indent``, at the indentation's width with end_offset -1 -- or the
  TabError, when tabs and spaces make the depth ambiguous;
- at a block's column, it closes the blocks inside that one, and in single
  mode the block still open at the end of the input is ``invalid syntax``
  there;
- between two blocks' columns, it is ``unindent does not match any outer
  indentation level``, at the end of the line;
- at the left margin, it closes every block, and the input stands.

Exec input is always read with a final newline, which makes the line blank,
so this is eval, single and func_type input only.  Grail skipped the line
as if blank, so ``eval('x\\n  ')`` answered x and ``compile('if x:\\n
pass\\n  ', f, 'single')`` compiled.

Grail's tokenizer was also told that single input ended in a newline, which
CPython does not add to it: a backslash ending single input was ``unexpected
EOF while parsing`` where CPython, reading on into nothing, reports
``unexpected character after line continuation character``.  And the width
of an unexpected indent left out form feeds, which CPython's offset counts
(`` \\f x`` is offset 3) -- in exec input too.

Each source is compiled, and in eval and single mode also parsed with
ast.parse, which has to agree.  Func_type input, which compile() takes only
as an AST, is parsed with ast.parse alone.  Neighbours that were already right are
checked as CONTROLS: exec input, a whitespace line followed by a newline, a
comment-only last line, a last line at the left margin, and a simple
statement in single mode, after which CPython never reads the line.

Left out: an unclosed bracket followed by such a line (``(x\\n  ``), where
the error's text keeps the bracket line's newline in Grail.  That is the
bracket error, in every mode, not this one.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import ast
import sys

EVAL = ['  ', '   ', '\t', ' \t', '\t ', 'x\n  ', 'x\n ', 'x\n\t', '1\n\n  ', '\n  ', '(x)\n\t',
        ' \x0c ', '\x0c\x0c  ',
        # controls: blank to the lexer, or at the left margin
        '\x0c', '  \x0c', 'x  ', 'x\n  # c', '  # c', 'x\n\n', 'x\n  \n', 'x \\']

SINGLE = ['  ', '\t', '\n  ', '# c\n  ', ' \x0c x',
          'if x:\n  pass\n  ', 'if x:\n  pass\n    ', 'if x:\n  pass\n ', 'if x:\n  pass\n\t',
          'if x:\n  pass\n\t\t', 'if x:\n  if y:\n    pass\n  ', 'if x:\n  pass\n\n  ',
          'if x:\n  pass\n\x0c  ', 'if x:\n\tpass\n\t', 'if x:\n\tpass\n        ',
          'class C:\n  def f(self):\n    pass\n  ', 'if x:\n  pass\nelse:\n  pass\n  ',
          'if x:\n  pass\n  \n  ', 'def f():\n  return 1\n  ', 'if x:\n    pass\n  ', 'if x: pass\n  ',
          'x = 1 \\',
          # controls
          'if x:\n  pass\n\x0c', 'if x:\n  pass\n \x0c', 'if x:\n  if y:\n    pass\n\x0c',
          'if x:\n  pass\n  \n', 'if x:\n  pass\n\n', 'if x:\n  pass\n', 'if x: pass\n',
          'if x:\n  pass\n  # c', 'if x:\n  pass\n  \\\n', 'x\n  ', 'x  \n  ', 'x\n\x0c', 'x;\n  ']

FUNC_TYPE = ['() -> int\n  ', '() -> int\n\t', '(int,\n  str) -> None\n  ', '() -> int\n \x0c  ',
             # controls
             '() -> int  ', '() -> int\n', '() -> int\n  # c', '() -> int\n\x0c', '() -> int\n \x0c']

EXEC = ['x\n \x0c y\n', 'x\n\x0c  y\n',
        # controls
        '  ', 'x\n  ', 'if x:\n  pass\n    ', 'if x:\n  pass\n ', 'x = 1 \\', 'if x:\n  pass\n \x0c  y\n']


def outcome(fn):
    try:
        fn()
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.text, e.end_lineno, e.end_offset)
    return 'ok'


def compiled(src, mode):
    if mode == 'func_type':
        return outcome(lambda: ast.parse(src, mode=mode))
    c = outcome(lambda: compile(src, '<s>', mode))
    if mode == 'exec':
        return c
    p = outcome(lambda: ast.parse(src, mode=mode))
    return c if c == p else ('compile and ast.parse differ', c, p)


def _results():
    out = {}
    for mode, sources in (('eval', EVAL), ('single', SINGLE), ('func_type', FUNC_TYPE),
                          ('exec', EXEC)):
        for src in sources:
            out['%s %r' % (mode, src)] = compiled(src, mode)
    ns = {'x': 1}
    out["eval() 'x\\n  '"] = outcome(lambda: eval('x\n  ', ns))
    out["eval() 'x\\n\\t'"] = outcome(lambda: eval('x\n\t', ns))
    out["eval() '  x'"] = outcome(lambda: eval('  x', ns))
    out["exec() 'x\\n  '"] = outcome(lambda: exec('x\n  ', ns))
    return out


EXPECTED = {
    "eval '  '": ('IndentationError', 'unexpected indent', 1, 2, '  ', 1, -1),
    "eval '   '": ('IndentationError', 'unexpected indent', 1, 3, '   ', 1, -1),
    "eval '\\t'": ('IndentationError', 'unexpected indent', 1, 1, '\t', 1, -1),
    "eval ' \\t'": ('IndentationError', 'unexpected indent', 1, 2, ' \t', 1, -1),
    "eval '\\t '": ('IndentationError', 'unexpected indent', 1, 2, '\t ', 1, -1),
    "eval 'x\\n  '": ('IndentationError', 'unexpected indent', 2, 2, '  ', 2, -1),
    "eval 'x\\n '": ('IndentationError', 'unexpected indent', 2, 1, ' ', 2, -1),
    "eval 'x\\n\\t'": ('IndentationError', 'unexpected indent', 2, 1, '\t', 2, -1),
    "eval '1\\n\\n  '": ('IndentationError', 'unexpected indent', 3, 2, '  ', 3, -1),
    "eval '\\n  '": ('IndentationError', 'unexpected indent', 2, 2, '  ', 2, -1),
    "eval '(x)\\n\\t'": ('IndentationError', 'unexpected indent', 2, 1, '\t', 2, -1),
    "eval ' \\x0c '": ('IndentationError', 'unexpected indent', 1, 3, ' \x0c ', 1, -1),
    "eval '\\x0c\\x0c  '": ('IndentationError', 'unexpected indent', 1, 4, '\x0c\x0c  ', 1, -1),
    "eval '\\x0c'": ('SyntaxError', 'invalid syntax', 1, 0, '\x0c', 1, 0),
    "eval '  \\x0c'": ('SyntaxError', 'invalid syntax', 1, 0, '  \x0c', 1, 0),
    "eval 'x  '": 'ok',
    "eval 'x\\n  # c'": 'ok',
    "eval '  # c'": ('SyntaxError', 'invalid syntax', 1, 0, '  # c', 1, 0),
    "eval 'x\\n\\n'": 'ok',
    "eval 'x\\n  \\n'": 'ok',
    "eval 'x \\\\'": ('SyntaxError', 'unexpected character after line continuation character', 1, 3, 'x \\', 1, 0),
    "single '  '": ('IndentationError', 'unexpected indent', 1, 2, '  ', 1, -1),
    "single '\\t'": ('IndentationError', 'unexpected indent', 1, 1, '\t', 1, -1),
    "single '\\n  '": ('IndentationError', 'unexpected indent', 2, 2, '  ', 2, -1),
    "single '# c\\n  '": ('IndentationError', 'unexpected indent', 2, 2, '  ', 2, -1),
    "single ' \\x0c x'": ('IndentationError', 'unexpected indent', 1, 3, ' \x0c x', 1, -1),
    "single 'if x:\\n  pass\\n  '": ('SyntaxError', 'invalid syntax', 3, 0, '  ', 3, 0),
    "single 'if x:\\n  pass\\n    '": ('IndentationError', 'unexpected indent', 3, 4, '    ', 3, -1),
    "single 'if x:\\n  pass\\n '": ('IndentationError', 'unindent does not match any outer indentation level', 3, 1, ' ', 3, -1),
    "single 'if x:\\n  pass\\n\\t'": ('TabError', 'inconsistent use of tabs and spaces in indentation', 3, 1, '\t', 3, 0),
    "single 'if x:\\n  pass\\n\\t\\t'": ('TabError', 'inconsistent use of tabs and spaces in indentation', 3, 1, '\t\t', 3, 0),
    "single 'if x:\\n  if y:\\n    pass\\n  '": ('SyntaxError', 'invalid syntax', 4, 0, '  ', 4, 0),
    "single 'if x:\\n  pass\\n\\n  '": ('SyntaxError', 'invalid syntax', 4, 0, '  ', 4, 0),
    "single 'if x:\\n  pass\\n\\x0c  '": ('SyntaxError', 'invalid syntax', 3, 0, '\x0c  ', 3, 0),
    "single 'if x:\\n\\tpass\\n\\t'": ('SyntaxError', 'invalid syntax', 3, 0, '\t', 3, 0),
    "single 'if x:\\n\\tpass\\n        '": ('TabError', 'inconsistent use of tabs and spaces in indentation', 3, 1, '        ', 3, 0),
    "single 'class C:\\n  def f(self):\\n    pass\\n  '": ('SyntaxError', 'invalid syntax', 4, 0, '  ', 4, 0),
    "single 'if x:\\n  pass\\nelse:\\n  pass\\n  '": ('SyntaxError', 'invalid syntax', 5, 0, '  ', 5, 0),
    "single 'if x:\\n  pass\\n  \\n  '": ('SyntaxError', 'invalid syntax', 4, 0, '  ', 4, 0),
    "single 'def f():\\n  return 1\\n  '": ('SyntaxError', 'invalid syntax', 3, 0, '  ', 3, 0),
    "single 'if x:\\n    pass\\n  '": ('IndentationError', 'unindent does not match any outer indentation level', 3, 2, '  ', 3, -1),
    "single 'if x: pass\\n  '": ('IndentationError', 'unexpected indent', 2, 2, '  ', 2, -1),
    "single 'x = 1 \\\\'": ('SyntaxError', 'unexpected character after line continuation character', 1, 7, 'x = 1 \\', 1, 0),
    "single 'if x:\\n  pass\\n\\x0c'": 'ok',
    "single 'if x:\\n  pass\\n \\x0c'": 'ok',
    "single 'if x:\\n  if y:\\n    pass\\n\\x0c'": 'ok',
    "single 'if x:\\n  pass\\n  \\n'": 'ok',
    "single 'if x:\\n  pass\\n\\n'": 'ok',
    "single 'if x:\\n  pass\\n'": 'ok',
    "single 'if x: pass\\n'": 'ok',
    "single 'if x:\\n  pass\\n  # c'": ('SyntaxError', 'invalid syntax', 3, 0, '  # c', 3, 0),
    "single 'if x:\\n  pass\\n  \\\\\\n'": ('SyntaxError', 'unexpected EOF while parsing', 3, 4, '  \\\n', 3, -1),
    "single 'x\\n  '": 'ok',
    "single 'x  \\n  '": 'ok',
    "single 'x\\n\\x0c'": 'ok',
    "single 'x;\\n  '": 'ok',
    "func_type '() -> int\\n  '": ('IndentationError', 'unexpected indent', 2, 2, '  ', 2, -1),
    "func_type '() -> int\\n\\t'": ('IndentationError', 'unexpected indent', 2, 1, '\t', 2, -1),
    "func_type '(int,\\n  str) -> None\\n  '": ('IndentationError', 'unexpected indent', 3, 2, '  ', 3, -1),
    "func_type '() -> int\\n \\x0c  '": ('IndentationError', 'unexpected indent', 2, 4, ' \x0c  ', 2, -1),
    "func_type '() -> int  '": 'ok',
    "func_type '() -> int\\n'": 'ok',
    "func_type '() -> int\\n  # c'": 'ok',
    "func_type '() -> int\\n\\x0c'": 'ok',
    "func_type '() -> int\\n \\x0c'": 'ok',
    "exec 'x\\n \\x0c y\\n'": ('IndentationError', 'unexpected indent', 2, 3, ' \x0c y\n', 2, -1),
    "exec 'x\\n\\x0c  y\\n'": ('IndentationError', 'unexpected indent', 2, 3, '\x0c  y\n', 2, -1),
    "exec '  '": 'ok',
    "exec 'x\\n  '": 'ok',
    "exec 'if x:\\n  pass\\n    '": 'ok',
    "exec 'if x:\\n  pass\\n '": 'ok',
    "exec 'x = 1 \\\\'": ('SyntaxError', 'unexpected EOF while parsing', 1, 8, 'x = 1 \\\n', 1, -1),
    "exec 'if x:\\n  pass\\n \\x0c  y\\n'": 'ok',
    "eval() 'x\\n  '": ('IndentationError', 'unexpected indent', 2, 2, '  ', 2, -1),
    "eval() 'x\\n\\t'": ('IndentationError', 'unexpected indent', 2, 1, '\t', 2, -1),
    "eval() '  x'": 'ok',
    "exec() 'x\\n  '": 'ok',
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
