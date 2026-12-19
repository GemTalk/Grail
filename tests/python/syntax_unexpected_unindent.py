"""A parse that fails at a DEDENT is ``IndentationError: unexpected unindent``.

CPython's generic syntax error looks at the furthest token the parse read
(Parser/pegen_errors.c, _Pypegen_set_syntax_error).  At an INDENT it is
``unexpected indent`` and at a DEDENT ``unexpected unindent``, both
IndentationErrors.  Grail said ``invalid syntax`` for the DEDENT.  The usual
way to get there is a decorator with nothing after it at the end of a block.

CPython's tokenizer gives a DEDENT no column, so the error is placed where
the tokenizer stands, with end_offset -1.  In the middle of the input that is
after the indentation of the line the DEDENT returns to.  At the end of the
input it is after the last character of the last line read, and blank and
comment lines count.  When Grail reached the end of the input it put the
error on the line after the last one, with no text.

CONTROLS are the neighbouring errors.  They were right before and must stay
right: an unexpected INDENT, an unindent that matches no outer level, a
TabError, and a decorator followed by a statement that is not a definition.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import ast
import sys
import traceback

UNINDENT = [
    ('if x:\n  @d\ny = 1\n', 'exec'),
    ('if x:\n  @d\n', 'exec'),
    ('if x:\n  @d', 'exec'),
    ('if x:\n  @d', 'single'),
    ('if x:\n  @d\n', 'single'),
    ('class A:\n  @d\n\n\ny = 1\n', 'exec'),
    ('if x:\n  @d\n# c\n', 'exec'),
    ('if x:\n  @d\n\n\n', 'exec'),
    ('if x:\n  @d\n  \n', 'exec'),
    ('if x:\n  if y:\n    @d\n', 'exec'),
    ('if x:\n  if y:\n    @d\nz\n', 'exec'),
    ('if x:\n  if y:\n    @d\n  z\n', 'exec'),
    ('if x:\n    @d\n  # c\nz\n', 'exec'),
    ('def f():\n  @d\n  @e\nx\n', 'exec'),
    ('class A:\n  @property\n\nx = 1\n', 'exec'),
    ('if x:\n  @d\ncaf\u00e9 = 1\n', 'exec'),
    ('for x in y:\n  @d\nelse:\n  pass\n', 'exec'),
    ('if x:\n  @d\nelse:\n  pass\n', 'exec'),
    ('try:\n  @d\nexcept:\n  pass\n', 'exec'),
    ('if x:\n  pass\n  @d\nz\n', 'exec'),
    ('if x:\n  @(a +\n b)\nz\n', 'exec'),
    ('async def f():\n  @d\nx\n', 'exec'),
    ('if x:\n  @d\nif y:\n  pass\n', 'exec'),
]

CONTROLS = [
    ('  x', 'exec'),
    ('x\n  y\n', 'exec'),
    ('if x:\n    pass\n  else:\n', 'exec'),
    ('if x:\n  @d\n\ty\n', 'exec'),
    ('x = 1\n@d\ny = 2\n', 'exec'),
    ('if x:\n  @d\n', 'eval'),
]

RENDERED = [
    ('if x:\n  @d\ny = 1\n', 'exec'),
    ('if x:\n  @d\n', 'exec'),
]


def locate(src, mode):
    try:
        compile(src, '<fixture>', mode)
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.text,
                e.end_lineno, e.end_offset)
    return 'compiled'


def locate_ast(src, mode):
    try:
        ast.parse(src, mode=mode)
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.text,
                e.end_lineno, e.end_offset)
    return 'parsed'


def caught_as_indentation_error(src):
    try:
        exec(src, {})
    except IndentationError as e:
        return ('IndentationError', e.msg)
    except SyntaxError as e:
        return ('SyntaxError only', e.msg)
    return 'ran'


def render(src, mode):
    try:
        compile(src, '<fixture>', mode)
    except SyntaxError as e:
        return ''.join(traceback.format_exception_only(e))
    return 'compiled'


def _results():
    out = {}
    for group, cases in (('unindent', UNINDENT), ('control', CONTROLS)):
        for i, (src, mode) in enumerate(cases):
            out['%s %02d %s %r' % (group, i, mode, src)] = locate(src, mode)
    out['ast exec mid-input'] = locate_ast('if x:\n  @d\ny = 1\n', 'exec')
    out['ast exec at the end'] = locate_ast('if x:\n  @d\n', 'exec')
    out['except IndentationError'] = caught_as_indentation_error('if x:\n  @d\ny = 1\n')
    for i, (src, mode) in enumerate(RENDERED):
        out['rendered %02d %s %r' % (i, mode, src)] = render(src, mode)
    return out


EXPECTED = {
    "unindent 00 exec 'if x:\\n  @d\\ny = 1\\n'": ('IndentationError', 'unexpected unindent', 3, 0, 'y = 1\n', 3, -1),
    "unindent 01 exec 'if x:\\n  @d\\n'": ('IndentationError', 'unexpected unindent', 2, 5, '  @d\n', 2, -1),
    "unindent 02 exec 'if x:\\n  @d'": ('IndentationError', 'unexpected unindent', 2, 5, '  @d\n', 2, -1),
    "unindent 03 single 'if x:\\n  @d'": ('IndentationError', 'unexpected unindent', 2, 4, '  @d', 2, -1),
    "unindent 04 single 'if x:\\n  @d\\n'": ('IndentationError', 'unexpected unindent', 2, 5, '  @d\n', 2, -1),
    "unindent 05 exec 'class A:\\n  @d\\n\\n\\ny = 1\\n'": ('IndentationError', 'unexpected unindent', 5, 0, 'y = 1\n', 5, -1),
    "unindent 06 exec 'if x:\\n  @d\\n# c\\n'": ('IndentationError', 'unexpected unindent', 3, 4, '# c\n', 3, -1),
    "unindent 07 exec 'if x:\\n  @d\\n\\n\\n'": ('IndentationError', 'unexpected unindent', 4, 1, '\n', 4, -1),
    "unindent 08 exec 'if x:\\n  @d\\n  \\n'": ('IndentationError', 'unexpected unindent', 3, 3, '  \n', 3, -1),
    "unindent 09 exec 'if x:\\n  if y:\\n    @d\\n'": ('IndentationError', 'unexpected unindent', 3, 7, '    @d\n', 3, -1),
    "unindent 10 exec 'if x:\\n  if y:\\n    @d\\nz\\n'": ('IndentationError', 'unexpected unindent', 4, 0, 'z\n', 4, -1),
    "unindent 11 exec 'if x:\\n  if y:\\n    @d\\n  z\\n'": ('IndentationError', 'unexpected unindent', 4, 2, '  z\n', 4, -1),
    "unindent 12 exec 'if x:\\n    @d\\n  # c\\nz\\n'": ('IndentationError', 'unexpected unindent', 4, 0, 'z\n', 4, -1),
    "unindent 13 exec 'def f():\\n  @d\\n  @e\\nx\\n'": ('IndentationError', 'unexpected unindent', 4, 0, 'x\n', 4, -1),
    "unindent 14 exec 'class A:\\n  @property\\n\\nx = 1\\n'": ('IndentationError', 'unexpected unindent', 4, 0, 'x = 1\n', 4, -1),
    "unindent 15 exec 'if x:\\n  @d\\ncafé = 1\\n'": ('IndentationError', 'unexpected unindent', 3, 0, 'café = 1\n', 3, -1),
    "unindent 16 exec 'for x in y:\\n  @d\\nelse:\\n  pass\\n'": ('IndentationError', 'unexpected unindent', 3, 0, 'else:\n', 3, -1),
    "unindent 17 exec 'if x:\\n  @d\\nelse:\\n  pass\\n'": ('IndentationError', 'unexpected unindent', 3, 0, 'else:\n', 3, -1),
    "unindent 18 exec 'try:\\n  @d\\nexcept:\\n  pass\\n'": ('IndentationError', 'unexpected unindent', 3, 0, 'except:\n', 3, -1),
    "unindent 19 exec 'if x:\\n  pass\\n  @d\\nz\\n'": ('IndentationError', 'unexpected unindent', 4, 0, 'z\n', 4, -1),
    "unindent 20 exec 'if x:\\n  @(a +\\n b)\\nz\\n'": ('IndentationError', 'unexpected unindent', 4, 0, 'z\n', 4, -1),
    "unindent 21 exec 'async def f():\\n  @d\\nx\\n'": ('IndentationError', 'unexpected unindent', 3, 0, 'x\n', 3, -1),
    "unindent 22 exec 'if x:\\n  @d\\nif y:\\n  pass\\n'": ('IndentationError', 'unexpected unindent', 3, 0, 'if y:\n', 3, -1),
    "control 00 exec '  x'": ('IndentationError', 'unexpected indent', 1, 2, '  x\n', 1, -1),
    "control 01 exec 'x\\n  y\\n'": ('IndentationError', 'unexpected indent', 2, 2, '  y\n', 2, -1),
    "control 02 exec 'if x:\\n    pass\\n  else:\\n'": ('IndentationError', 'unindent does not match any outer indentation level', 3, 8, '  else:\n', 3, -1),
    "control 03 exec 'if x:\\n  @d\\n\\ty\\n'": ('TabError', 'inconsistent use of tabs and spaces in indentation', 3, 1, '\ty\n', 3, 0),
    "control 04 exec 'x = 1\\n@d\\ny = 2\\n'": ('SyntaxError', 'invalid syntax', 3, 1, 'y = 2\n', 3, 2),
    "control 05 eval 'if x:\\n  @d\\n'": ('SyntaxError', 'invalid syntax', 1, 1, 'if x:\n', 1, 3),
    'ast exec mid-input': ('IndentationError', 'unexpected unindent', 3, 0, 'y = 1\n', 3, -1),
    'ast exec at the end': ('IndentationError', 'unexpected unindent', 2, 5, '  @d\n', 2, -1),
    'except IndentationError': ('IndentationError', 'unexpected unindent'),
    "rendered 00 exec 'if x:\\n  @d\\ny = 1\\n'": '  File "<fixture>", line 3\n    y = 1\nIndentationError: unexpected unindent\n',
    "rendered 01 exec 'if x:\\n  @d\\n'": '  File "<fixture>", line 2\n    @d\n      ^\nIndentationError: unexpected unindent\n',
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
