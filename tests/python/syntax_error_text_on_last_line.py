"""A SyntaxError on the last line of exec input has text ending in a newline.

CPython ends exec input, and a module's source, in a newline whether or not
it does (Parser/tokenizer/helpers.c, translate_newlines), and a SyntaxError's
text is the line it is on.  So ``exec('a b')`` raises with text 'a b\\n'.
Eval and single input are read as given, and keep 'a b'.  Grail added no
newline, so every error on the last line of exec input lost it -- test_eof's
test_line_continuation_EOF among them.

Errors the lexer reports keep no newline in either mode (an unterminated
string), and the compiler's carry no text at all; both are here so the
newline is shown to belong to the parser's errors only.

BLOCK_SOURCES are a block missing at the end of the input, ``if x:\\n``.
There CPython has no token to point at and reports where its tokenizer
stands: on the last line, after its last character, with end_offset -1.
Grail reported the line after the last one, with no text, for any source
ending in a newline, and so for all exec input once it ended in one.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import sys
import warnings

SOURCES = [
    # test_eof test_line_continuation_EOF
    ('\u00e4 = 5\\', 'exec'),
    ('\u00e4 = 5\\'.encode(), 'exec'),
    ('# coding:latin1\n\u00e4 = 5\\'.encode('latin1'), 'exec'),
    ('\\', 'exec'),
    ('x = 5\\\n', 'exec'),
    # the parser's errors, on a last line with no newline
    ('1 +', 'exec'),
    ('a b', 'exec'),
    ('x = 1\na b', 'exec'),
    ('f(**k, *a)', 'exec'),
    ('del f()', 'exec'),
    ('1 = 2', 'exec'),
    ('print "x"', 'exec'),
    ('$', 'exec'),
    ('a $', 'exec'),
    ('f"{x!z}"', 'exec'),
    ('x = 1 +\r', 'exec'),
    # brackets and indentation
    ('x = (', 'exec'),
    ('f(', 'exec'),
    ('  x', 'exec'),
    ('x\n  y', 'exec'),
    ('if x:\n  pass\n else:', 'exec'),
    ('if x:', 'exec'),
    ('def f():', 'exec'),
    # a lexer error keeps no newline; a compiler error has no text
    ('x = "abc', 'exec'),
    ('break', 'exec'),
    ('x = 1\nbreak', 'exec'),
    # eval and single input get no newline
    ('1 +', 'eval'),
    ('a b', 'eval'),
    ('(', 'eval'),
    ('1 +', 'single'),
    ('a b', 'single'),
    ('(', 'single'),
    ('if x:', 'single'),
]

# A block missing at the end of the input: CPython reports where its
# tokenizer stands, after the last character of the last line, with
# end_offset -1.  Whole locations, since that is what these are about.
BLOCK_SOURCES = [
    ('if x:', 'exec'),
    ('if x:\n', 'exec'),
    ('if x:\n\n', 'exec'),
    ('if x:\n  \n', 'exec'),
    ('if x:\n# c\n', 'exec'),
    ('if x:  # c', 'exec'),
    ('if x:\n  pass\nelse:\n', 'exec'),
    ('def f():\n  if x:\n', 'exec'),
    ('def f():\n  if x:', 'exec'),
    ('def f():\n  if x:\n\n\n', 'exec'),
    ('class C:\n  def f(self):\n', 'exec'),
    ('class C[T]:\n', 'exec'),
    ('def f[T]():', 'exec'),
    ('if x:\nfoo', 'exec'),
    ('if x:', 'single'),
    ('if x:\n', 'single'),
]


def describe(src, mode):
    with warnings.catch_warnings():
        warnings.simplefilter('ignore')
        try:
            compile(src, '<fixture>', mode)
        except SyntaxError as e:
            return (type(e).__name__, e.msg, e.lineno, e.text)
        return 'compiled'


def locate(src, mode):
    try:
        compile(src, '<fixture>', mode)
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.text,
                e.end_lineno, e.end_offset)
    return 'compiled'


def _results():
    out = {'%02d %s %r' % (i, mode, src): describe(src, mode)
           for i, (src, mode) in enumerate(SOURCES)}
    out.update({'block %02d %s %r' % (i, mode, src): locate(src, mode)
                for i, (src, mode) in enumerate(BLOCK_SOURCES)})
    return out


EXPECTED = {
    "00 exec 'ä = 5\\\\'": ('SyntaxError', 'unexpected EOF while parsing', 1, 'ä = 5\\\n'),
    "01 exec b'\\xc3\\xa4 = 5\\\\'": ('SyntaxError', 'unexpected EOF while parsing', 1, 'ä = 5\\\n'),
    "02 exec b'# coding:latin1\\n\\xe4 = 5\\\\'": ('SyntaxError', 'unexpected EOF while parsing', 2, 'ä = 5\\\n'),
    "03 exec '\\\\'": ('SyntaxError', 'unexpected EOF while parsing', 1, '\\\n'),
    "04 exec 'x = 5\\\\\\n'": ('SyntaxError', 'unexpected EOF while parsing', 1, 'x = 5\\\n'),
    "05 exec '1 +'": ('SyntaxError', 'invalid syntax', 1, '1 +\n'),
    "06 exec 'a b'": ('SyntaxError', 'invalid syntax', 1, 'a b\n'),
    "07 exec 'x = 1\\na b'": ('SyntaxError', 'invalid syntax', 2, 'a b\n'),
    "08 exec 'f(**k, *a)'": ('SyntaxError', 'iterable argument unpacking follows keyword argument unpacking', 1, 'f(**k, *a)\n'),
    "09 exec 'del f()'": ('SyntaxError', 'cannot delete function call', 1, 'del f()\n'),
    "10 exec '1 = 2'": ('SyntaxError', "cannot assign to literal here. Maybe you meant '==' instead of '='?", 1, '1 = 2\n'),
    '11 exec \'print "x"\'': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 'print "x"\n'),
    "12 exec '$'": ('SyntaxError', 'invalid syntax', 1, '$\n'),
    "13 exec 'a $'": ('SyntaxError', 'invalid syntax', 1, 'a $\n'),
    '14 exec \'f"{x!z}"\'': ('SyntaxError', "f-string: invalid conversion character 'z': expected 's', 'r', or 'a'", 1, 'f"{x!z}"\n'),
    "15 exec 'x = 1 +\\r'": ('SyntaxError', 'invalid syntax', 1, 'x = 1 +\n'),
    "16 exec 'x = ('": ('SyntaxError', "'(' was never closed", 1, 'x = (\n'),
    "17 exec 'f('": ('SyntaxError', "'(' was never closed", 1, 'f(\n'),
    "18 exec '  x'": ('IndentationError', 'unexpected indent', 1, '  x\n'),
    "19 exec 'x\\n  y'": ('IndentationError', 'unexpected indent', 2, '  y\n'),
    "20 exec 'if x:\\n  pass\\n else:'": ('IndentationError', 'unindent does not match any outer indentation level', 3, ' else:\n'),
    "21 exec 'if x:'": ('IndentationError', "expected an indented block after 'if' statement on line 1", 1, 'if x:\n'),
    "22 exec 'def f():'": ('IndentationError', 'expected an indented block after function definition on line 1', 1, 'def f():\n'),
    '23 exec \'x = "abc\'': ('SyntaxError', 'unterminated string literal (detected at line 1)', 1, 'x = "abc'),
    "24 exec 'break'": ('SyntaxError', "'break' outside loop", 1, None),
    "25 exec 'x = 1\\nbreak'": ('SyntaxError', "'break' outside loop", 2, None),
    "26 eval '1 +'": ('SyntaxError', 'invalid syntax', 1, '1 +'),
    "27 eval 'a b'": ('SyntaxError', 'invalid syntax', 1, 'a b'),
    "28 eval '('": ('SyntaxError', "'(' was never closed", 1, '('),
    "29 single '1 +'": ('SyntaxError', 'invalid syntax', 1, '1 +'),
    "30 single 'a b'": ('SyntaxError', 'invalid syntax', 1, 'a b'),
    "31 single '('": ('SyntaxError', "'(' was never closed", 1, '('),
    "32 single 'if x:'": ('IndentationError', "expected an indented block after 'if' statement on line 1", 1, 'if x:'),
    "block 00 exec 'if x:'": ('IndentationError', "expected an indented block after 'if' statement on line 1", 1, 6, 'if x:\n', 1, -1),
    "block 01 exec 'if x:\\n'": ('IndentationError', "expected an indented block after 'if' statement on line 1", 1, 6, 'if x:\n', 1, -1),
    "block 02 exec 'if x:\\n\\n'": ('IndentationError', "expected an indented block after 'if' statement on line 1", 2, 1, '\n', 2, -1),
    "block 03 exec 'if x:\\n  \\n'": ('IndentationError', "expected an indented block after 'if' statement on line 1", 2, 3, '  \n', 2, -1),
    "block 04 exec 'if x:\\n# c\\n'": ('IndentationError', "expected an indented block after 'if' statement on line 1", 2, 4, '# c\n', 2, -1),
    "block 05 exec 'if x:  # c'": ('IndentationError', "expected an indented block after 'if' statement on line 1", 1, 11, 'if x:  # c\n', 1, -1),
    "block 06 exec 'if x:\\n  pass\\nelse:\\n'": ('IndentationError', "expected an indented block after 'else' statement on line 3", 3, 6, 'else:\n', 3, -1),
    "block 07 exec 'def f():\\n  if x:\\n'": ('IndentationError', "expected an indented block after 'if' statement on line 2", 2, 8, '  if x:\n', 2, -1),
    "block 08 exec 'def f():\\n  if x:'": ('IndentationError', "expected an indented block after 'if' statement on line 2", 2, 8, '  if x:\n', 2, -1),
    "block 09 exec 'def f():\\n  if x:\\n\\n\\n'": ('IndentationError', "expected an indented block after 'if' statement on line 2", 4, 1, '\n', 4, -1),
    "block 10 exec 'class C:\\n  def f(self):\\n'": ('IndentationError', 'expected an indented block after function definition on line 2', 2, 15, '  def f(self):\n', 2, -1),
    "block 11 exec 'class C[T]:\\n'": ('IndentationError', 'expected an indented block after class definition on line 1', 1, 12, 'class C[T]:\n', 1, -1),
    "block 12 exec 'def f[T]():'": ('IndentationError', 'expected an indented block after function definition on line 1', 1, 12, 'def f[T]():\n', 1, -1),
    "block 13 exec 'if x:\\nfoo'": ('IndentationError', "expected an indented block after 'if' statement on line 1", 2, 1, 'foo\n', 2, 4),
    "block 14 single 'if x:'": ('IndentationError', "expected an indented block after 'if' statement on line 1", 1, 5, 'if x:', 1, -1),
    "block 15 single 'if x:\\n'": ('IndentationError', "expected an indented block after 'if' statement on line 1", 1, 6, 'if x:\n', 1, -1),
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
