"""A SyntaxError at a token the end of the input supplies is located as CPython does.

Eval and single input are read as given, so one with no newline of its own
ends in a NEWLINE token that is not in the text, and every input ends in an
ENDMARKER.  CPython's tokenizer gives such a token no column (col_offset -1,
Parser/pegen.c, initialize_token).  Its line is the last line read, a blank
or comment line included, and line 0 when there is no input.  Its text is
that line as read.  The offsets depend on how the error is raised:

* KNOWN: at a known location (RAISE_SYNTAX_ERROR_KNOWN_LOCATION): the
  generic ``invalid syntax``, and a forced token such as the colon after
  ``def f()``.  The column plus one, so offset 0 and end_offset 0.
* LAST: at the last token read (RAISE_SYNTAX_ERROR, _ON_NEXT_TOKEN): the
  ``expected ':'`` of ``if x``, ``class A``, ``except E`` and the rest.  Where
  the tokenizer stands, so offset is the length of the last line and
  end_offset is -1.
* FROM: from the token to where the tokenizer stands
  (RAISE_SYNTAX_ERROR_STARTING_FROM): ``import`` with no names.  Offset 0,
  end_offset the length of the last line.

Grail placed all of them one column past the end of the last line with a
width of one, and the ENDMARKER on the line after the last one, with no text.

CONTROLS are the same errors at a NEWLINE that IS in the text (exec input
always ends in one).  These were right before and must stay right.
RENDERED shows what a user reads: traceback.format_exception_only.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import ast
import sys
import traceback
import warnings

KNOWN = [
    ('1 +', 'eval'),
    ('1 +  ', 'eval'),
    ('lambda x', 'eval'),
    ('not', 'eval'),
    ('a.', 'eval'),
    ('1 if', 'eval'),
    ('await', 'eval'),
    ('# c', 'eval'),
    ('\n', 'eval'),
    ('\n\n', 'eval'),
    ('  \n', 'eval'),
    ('# c\n', 'eval'),
    ('', 'eval'),
    ('(1 +\n2) +', 'eval'),
    ('1 + \\\n2 +', 'eval'),
    ('a =', 'single'),
    ('x +=', 'single'),
    ('del', 'single'),
    ('from x', 'single'),
    ('async', 'single'),
    ('async def', 'single'),
    ('a, b =', 'single'),
    ('x = caf\u00e9 +', 'single'),
    # a forced token
    ('def f()', 'single'),
    ('def f() -> int', 'single'),
    ('try', 'single'),
    ('if x:\n  pass\nelse', 'single'),
    ('for x in y:\n  pass\nelse', 'single'),
    # the ENDMARKER, after a decorator with nothing to decorate
    ('@d', 'exec'),
    ('@d\n', 'exec'),
    ('@d\n\n', 'exec'),
    ('@d\n\n\n', 'exec'),
    ('x = 1\n@d', 'exec'),
    ('@d\n@e', 'exec'),
    ('@d\n# c', 'exec'),
    ('@d\n  # c\n', 'exec'),
    ('class A:\n  pass\n@d', 'exec'),
    ('def f():\n  return\n@d\n', 'exec'),
    ('@d', 'single'),
]

LAST = [
    ('if x', 'single'),
    ('while x', 'single'),
    ('for x in y', 'single'),
    ('async for x in y', 'single'),
    ('with a', 'single'),
    ('async with a', 'single'),
    ('with (a as b)', 'single'),
    ('class A', 'single'),
    ('class A(B)', 'single'),
    ('class A[T]', 'single'),
    ('match x', 'single'),
    ('if (a,\n b)', 'single'),
    ('if x:\n  pass\nelif y', 'single'),
    ('try:\n  pass\nexcept', 'single'),
    ('try:\n  pass\nexcept E', 'single'),
    ('try:\n  pass\nexcept* E', 'single'),
    ('try:\n  pass\nexcept*', 'single'),
    ('try:\n  pass', 'single'),
    ('match x:\n  case 1', 'single'),
    ('from x import a,', 'single'),
    ('a if b else', 'eval'),
    ('a if b else ', 'eval'),
    ('caf\u00e9 if b else', 'eval'),
    ('a if b else', 'single'),
]

FROM = [
    ('import', 'single'),
    ('from x import', 'single'),
    ('from . import', 'single'),
]

CONTROLS = [
    ('1 +\n', 'eval'),
    ('x\n1 +', 'eval'),
    ('x = 1 +', 'exec'),
    ('def f()', 'exec'),
    ('if x', 'exec'),
    ('class A', 'exec'),
    ('try:\n  pass\nexcept E', 'exec'),
    ('from x import a,', 'exec'),
    ('a if b else\n', 'eval'),
    ('a if b else', 'exec'),
    ('import', 'exec'),
    ('from x import', 'exec'),
]

RENDERED = [
    ('1 +', 'eval'),
    ('if x', 'single'),
    ('import', 'single'),
    ('@d', 'exec'),
]


def locate(src, mode):
    with warnings.catch_warnings():
        warnings.simplefilter('ignore')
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


def render(src, mode):
    try:
        compile(src, '<fixture>', mode)
    except SyntaxError as e:
        return ''.join(traceback.format_exception_only(e))
    return 'compiled'


def _results():
    out = {}
    for group, cases in (('known', KNOWN), ('last', LAST), ('from', FROM),
                         ('control', CONTROLS)):
        for i, (src, mode) in enumerate(cases):
            out['%s %02d %s %r' % (group, i, mode, src)] = locate(src, mode)
    out['bytes eval 1 +'] = locate(b'1 +', 'eval')
    out['ast eval 1 +'] = locate_ast('1 +', 'eval')
    out['ast exec @d'] = locate_ast('@d', 'exec')
    for i, (src, mode) in enumerate(RENDERED):
        out['rendered %02d %s %r' % (i, mode, src)] = render(src, mode)
    return out


EXPECTED = {
    "known 00 eval '1 +'": ('SyntaxError', 'invalid syntax', 1, 0, '1 +', 1, 0),
    "known 01 eval '1 +  '": ('SyntaxError', 'invalid syntax', 1, 0, '1 +  ', 1, 0),
    "known 02 eval 'lambda x'": ('SyntaxError', 'invalid syntax', 1, 0, 'lambda x', 1, 0),
    "known 03 eval 'not'": ('SyntaxError', 'invalid syntax', 1, 0, 'not', 1, 0),
    "known 04 eval 'a.'": ('SyntaxError', 'invalid syntax', 1, 0, 'a.', 1, 0),
    "known 05 eval '1 if'": ('SyntaxError', 'invalid syntax', 1, 0, '1 if', 1, 0),
    "known 06 eval 'await'": ('SyntaxError', 'invalid syntax', 1, 0, 'await', 1, 0),
    "known 07 eval '# c'": ('SyntaxError', 'invalid syntax', 1, 0, '# c', 1, 0),
    "known 08 eval '\\n'": ('SyntaxError', 'invalid syntax', 1, 0, '\n', 1, 0),
    "known 09 eval '\\n\\n'": ('SyntaxError', 'invalid syntax', 2, 0, '\n', 2, 0),
    "known 10 eval '  \\n'": ('SyntaxError', 'invalid syntax', 1, 0, '  \n', 1, 0),
    "known 11 eval '# c\\n'": ('SyntaxError', 'invalid syntax', 1, 0, '# c\n', 1, 0),
    "known 12 eval ''": ('SyntaxError', 'invalid syntax', 0, 0, '', 0, 0),
    "known 13 eval '(1 +\\n2) +'": ('SyntaxError', 'invalid syntax', 2, 0, '2) +', 2, 0),
    "known 14 eval '1 + \\\\\\n2 +'": ('SyntaxError', 'invalid syntax', 2, 0, '2 +', 2, 0),
    "known 15 single 'a ='": ('SyntaxError', 'invalid syntax', 1, 0, 'a =', 1, 0),
    "known 16 single 'x +='": ('SyntaxError', 'invalid syntax', 1, 0, 'x +=', 1, 0),
    "known 17 single 'del'": ('SyntaxError', 'invalid syntax', 1, 0, 'del', 1, 0),
    "known 18 single 'from x'": ('SyntaxError', 'invalid syntax', 1, 0, 'from x', 1, 0),
    "known 19 single 'async'": ('SyntaxError', 'invalid syntax', 1, 0, 'async', 1, 0),
    "known 20 single 'async def'": ('SyntaxError', 'invalid syntax', 1, 0, 'async def', 1, 0),
    "known 21 single 'a, b ='": ('SyntaxError', 'invalid syntax', 1, 0, 'a, b =', 1, 0),
    "known 22 single 'x = café +'": ('SyntaxError', 'invalid syntax', 1, 0, 'x = café +', 1, 0),
    "known 23 single 'def f()'": ('SyntaxError', "expected ':'", 1, 0, 'def f()', 1, 0),
    "known 24 single 'def f() -> int'": ('SyntaxError', "expected ':'", 1, 0, 'def f() -> int', 1, 0),
    "known 25 single 'try'": ('SyntaxError', "expected ':'", 1, 0, 'try', 1, 0),
    "known 26 single 'if x:\\n  pass\\nelse'": ('SyntaxError', "expected ':'", 3, 0, 'else', 3, 0),
    "known 27 single 'for x in y:\\n  pass\\nelse'": ('SyntaxError', "expected ':'", 3, 0, 'else', 3, 0),
    "known 28 exec '@d'": ('SyntaxError', 'invalid syntax', 1, 0, '@d\n', 1, 0),
    "known 29 exec '@d\\n'": ('SyntaxError', 'invalid syntax', 1, 0, '@d\n', 1, 0),
    "known 30 exec '@d\\n\\n'": ('SyntaxError', 'invalid syntax', 2, 0, '\n', 2, 0),
    "known 31 exec '@d\\n\\n\\n'": ('SyntaxError', 'invalid syntax', 3, 0, '\n', 3, 0),
    "known 32 exec 'x = 1\\n@d'": ('SyntaxError', 'invalid syntax', 2, 0, '@d\n', 2, 0),
    "known 33 exec '@d\\n@e'": ('SyntaxError', 'invalid syntax', 2, 0, '@e\n', 2, 0),
    "known 34 exec '@d\\n# c'": ('SyntaxError', 'invalid syntax', 2, 0, '# c\n', 2, 0),
    "known 35 exec '@d\\n  # c\\n'": ('SyntaxError', 'invalid syntax', 2, 0, '  # c\n', 2, 0),
    "known 36 exec 'class A:\\n  pass\\n@d'": ('SyntaxError', 'invalid syntax', 3, 0, '@d\n', 3, 0),
    "known 37 exec 'def f():\\n  return\\n@d\\n'": ('SyntaxError', 'invalid syntax', 3, 0, '@d\n', 3, 0),
    "known 38 single '@d'": ('SyntaxError', 'invalid syntax', 1, 0, '@d', 1, 0),
    "last 00 single 'if x'": ('SyntaxError', "expected ':'", 1, 4, 'if x', 1, -1),
    "last 01 single 'while x'": ('SyntaxError', "expected ':'", 1, 7, 'while x', 1, -1),
    "last 02 single 'for x in y'": ('SyntaxError', "expected ':'", 1, 10, 'for x in y', 1, -1),
    "last 03 single 'async for x in y'": ('SyntaxError', "expected ':'", 1, 16, 'async for x in y', 1, -1),
    "last 04 single 'with a'": ('SyntaxError', "expected ':'", 1, 6, 'with a', 1, -1),
    "last 05 single 'async with a'": ('SyntaxError', "expected ':'", 1, 12, 'async with a', 1, -1),
    "last 06 single 'with (a as b)'": ('SyntaxError', "expected ':'", 1, 13, 'with (a as b)', 1, -1),
    "last 07 single 'class A'": ('SyntaxError', "expected ':'", 1, 7, 'class A', 1, -1),
    "last 08 single 'class A(B)'": ('SyntaxError', "expected ':'", 1, 10, 'class A(B)', 1, -1),
    "last 09 single 'class A[T]'": ('SyntaxError', "expected ':'", 1, 10, 'class A[T]', 1, -1),
    "last 10 single 'match x'": ('SyntaxError', "expected ':'", 1, 7, 'match x', 1, -1),
    "last 11 single 'if (a,\\n b)'": ('SyntaxError', "expected ':'", 2, 3, ' b)', 2, -1),
    "last 12 single 'if x:\\n  pass\\nelif y'": ('SyntaxError', "expected ':'", 3, 6, 'elif y', 3, -1),
    "last 13 single 'try:\\n  pass\\nexcept'": ('SyntaxError', "expected ':'", 3, 6, 'except', 3, -1),
    "last 14 single 'try:\\n  pass\\nexcept E'": ('SyntaxError', "expected ':'", 3, 8, 'except E', 3, -1),
    "last 15 single 'try:\\n  pass\\nexcept* E'": ('SyntaxError', "expected ':'", 3, 9, 'except* E', 3, -1),
    "last 16 single 'try:\\n  pass\\nexcept*'": ('SyntaxError', 'expected one or more exception types', 3, 7, 'except*', 3, -1),
    "last 17 single 'try:\\n  pass'": ('SyntaxError', "expected 'except' or 'finally' block", 2, 6, '  pass', 2, -1),
    "last 18 single 'match x:\\n  case 1'": ('SyntaxError', "expected ':'", 2, 8, '  case 1', 2, -1),
    "last 19 single 'from x import a,'": ('SyntaxError', 'trailing comma not allowed without surrounding parentheses', 1, 16, 'from x import a,', 1, -1),
    "last 20 eval 'a if b else'": ('SyntaxError', "expected expression after 'else', but statement is given", 1, 11, 'a if b else', 1, -1),
    "last 21 eval 'a if b else '": ('SyntaxError', "expected expression after 'else', but statement is given", 1, 12, 'a if b else ', 1, -1),
    "last 22 eval 'café if b else'": ('SyntaxError', "expected expression after 'else', but statement is given", 1, 14, 'café if b else', 1, -1),
    "last 23 single 'a if b else'": ('SyntaxError', "expected expression after 'else', but statement is given", 1, 11, 'a if b else', 1, -1),
    "from 00 single 'import'": ('SyntaxError', "Expected one or more names after 'import'", 1, 0, 'import', 1, 6),
    "from 01 single 'from x import'": ('SyntaxError', "Expected one or more names after 'import'", 1, 0, 'from x import', 1, 13),
    "from 02 single 'from . import'": ('SyntaxError', "Expected one or more names after 'import'", 1, 0, 'from . import', 1, 13),
    "control 00 eval '1 +\\n'": ('SyntaxError', 'invalid syntax', 1, 4, '1 +\n', 1, 5),
    "control 01 eval 'x\\n1 +'": ('SyntaxError', 'invalid syntax', 2, 1, '1 +', 2, 2),
    "control 02 exec 'x = 1 +'": ('SyntaxError', 'invalid syntax', 1, 8, 'x = 1 +\n', 1, 9),
    "control 03 exec 'def f()'": ('SyntaxError', "expected ':'", 1, 8, 'def f()\n', 1, 9),
    "control 04 exec 'if x'": ('SyntaxError', "expected ':'", 1, 5, 'if x\n', 1, 6),
    "control 05 exec 'class A'": ('SyntaxError', "expected ':'", 1, 8, 'class A\n', 1, 9),
    "control 06 exec 'try:\\n  pass\\nexcept E'": ('SyntaxError', "expected ':'", 3, 9, 'except E\n', 3, 10),
    "control 07 exec 'from x import a,'": ('SyntaxError', 'trailing comma not allowed without surrounding parentheses', 1, 17, 'from x import a,\n', 1, 18),
    "control 08 eval 'a if b else\\n'": ('SyntaxError', "expected expression after 'else', but statement is given", 1, 12, 'a if b else\n', 1, 13),
    "control 09 exec 'a if b else'": ('SyntaxError', "expected expression after 'else', but statement is given", 1, 12, 'a if b else\n', 1, 13),
    "control 10 exec 'import'": ('SyntaxError', "Expected one or more names after 'import'", 1, 7, 'import\n', 1, 7),
    "control 11 exec 'from x import'": ('SyntaxError', "Expected one or more names after 'import'", 1, 14, 'from x import\n', 1, 14),
    'bytes eval 1 +': ('SyntaxError', 'invalid syntax', 1, 0, '1 +', 1, 0),
    'ast eval 1 +': ('SyntaxError', 'invalid syntax', 1, 0, '1 +', 1, 0),
    'ast exec @d': ('SyntaxError', 'invalid syntax', 1, 0, '@d\n', 1, 0),
    "rendered 00 eval '1 +'": '  File "<fixture>", line 1\n    1 +\nSyntaxError: invalid syntax\n',
    "rendered 01 single 'if x'": '  File "<fixture>", line 1\n    if x\n       ^\nSyntaxError: expected \':\'\n',
    "rendered 02 single 'import'": '  File "<fixture>", line 1\n    import\nSyntaxError: Expected one or more names after \'import\'\n',
    "rendered 03 exec '@d'": '  File "<fixture>", line 1\n    @d\nSyntaxError: invalid syntax\n',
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
