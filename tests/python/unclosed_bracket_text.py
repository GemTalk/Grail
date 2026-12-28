"""SyntaxError.text for a bracket the source never closes.

CPython's ``'(' was never closed`` is raised by its tokenizer when it meets
the end of the input inside brackets (raise_unclosed_parentheses_error).  By
then the tokenizer has moved past the bracket's line, and when that line is
not the source's last it takes the text from its own buffer, cut at the
newline: ``y = (\\nz\\n`` has text ``'y = ('``.  Anything after the line
counts, a blank line or a comment too.  When the bracket's line IS the last
one, the text is the line as usual: with its newline in exec input, which
CPython ends in one whether or not it does (``'x = ('`` has text
``'x = (\\n'``), and as written in eval and single input.

Grail filled the text from the source line in every case, so it kept the
newline when a later line followed (#3347).  The message, line, offset and
end were already CPython's.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def error_of(src, mode='exec'):
    try:
        compile(src, '<test>', mode)
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.text, e.end_lineno, e.end_offset)
    return 'compiled'


EXEC = {
    # A later line follows the bracket's: the text has no newline.
    'a name on the next line': 'y = (\nz\n',
    'an error on the next line': '(\nx = = 1\n',
    'a statement on the next line': 'y = (\nfor 1 in x: pass\n',
    'a blank line after it': 'x = (\n\n',
    'two blank lines after it': 'x = (\n\n\n',
    'a comment on the next line': 'x = (\n# c\n',
    'a comment on its line': 'x = (  # c\nz\n',
    'a space before its newline': 'x = ( \nz\n',
    'a continuation backslash': 'x = (\\\nz\n',
    'not the first line': 'a = 1\nx = (\nz\n',
    'a list': 'x = [\n1,\n2\n',
    'a dict': 'x = {\n1: 2\n',
    'no newline at the end': 'x = (\nz',
    'two brackets on its line': 'x = ((\nz\n',
    'the inner bracket on a later line': 'x = (\n  (\nz\n',
    'an indented line': 'if x:\n  y = (\n  z\n',
    'a def': 'def f(\na,\n',
    'items on three lines': 'x = (1,\n 2,\n 3,\n',
    'four lines after it': 'x = (\nz\nw\nv\n',
    'a call with strings': 'print("a",\n      "b"\n',
    # The bracket's line is the last: the line with its newline.
    'the last line': 'x = (\n',
    'the last line, no newline': 'x = (',
    'the last line, a comment on it': 'x = (  # c\n',
    'the last line, not the first': 'a = 1\nx = (\n',
    'the last line, the inner bracket': 'x = (\n  [\n',
    'the last line, indented': 'if x:\n  y = (\n',
}

OTHER_MODES = {
    'eval: a later line': ('(\nz\n', 'eval'),
    'eval: a blank line after it': ('(\n\n', 'eval'),
    'eval: a call': ('f(a,\n b\n', 'eval'),
    'eval: the last line': ('(\n', 'eval'),
    'eval: the last line, no newline': ('(', 'eval'),
    'single: a later line': ('(\nz\n', 'single'),
    'single: a later line, no newline': ('(\nz', 'single'),
    'single: the last line': ('[\n', 'single'),
    'single: the last line, no newline': ('(', 'single'),
}

RESULTS = {k: error_of(v) for k, v in EXEC.items()}
RESULTS.update({k: error_of(src, mode) for k, (src, mode) in OTHER_MODES.items()})


def caret_line(src):
    """The traceback's source line for the error, as the traceback module
    prints it: the text is what it shows."""
    try:
        compile(src, '<test>', 'exec')
    except SyntaxError as e:
        import traceback
        return traceback.format_exception_only(e)[1:3]
    return None


RESULTS['the traceback shows the line and one caret under the bracket'] = caret_line('y = (\nz\n')


EXPECTED = {
    'a name on the next line': ('SyntaxError', "'(' was never closed", 1, 5, 'y = (', 1, 0),
    'an error on the next line': ('SyntaxError', "'(' was never closed", 1, 1, '(', 1, 0),
    'a statement on the next line': ('SyntaxError', "'(' was never closed", 1, 5, 'y = (', 1, 0),
    'a blank line after it': ('SyntaxError', "'(' was never closed", 1, 5, 'x = (', 1, 0),
    'two blank lines after it': ('SyntaxError', "'(' was never closed", 1, 5, 'x = (', 1, 0),
    'a comment on the next line': ('SyntaxError', "'(' was never closed", 1, 5, 'x = (', 1, 0),
    'a comment on its line': ('SyntaxError', "'(' was never closed", 1, 5, 'x = (  # c', 1, 0),
    'a space before its newline': ('SyntaxError', "'(' was never closed", 1, 5, 'x = ( ', 1, 0),
    'a continuation backslash': ('SyntaxError', "'(' was never closed", 1, 5, 'x = (\\', 1, 0),
    'not the first line': ('SyntaxError', "'(' was never closed", 2, 5, 'x = (', 2, 0),
    'a list': ('SyntaxError', "'[' was never closed", 1, 5, 'x = [', 1, 0),
    'a dict': ('SyntaxError', "'{' was never closed", 1, 5, 'x = {', 1, 0),
    'no newline at the end': ('SyntaxError', "'(' was never closed", 1, 5, 'x = (', 1, 0),
    'two brackets on its line': ('SyntaxError', "'(' was never closed", 1, 6, 'x = ((', 1, 0),
    'the inner bracket on a later line': ('SyntaxError', "'(' was never closed", 2, 3, '  (', 2, 0),
    'an indented line': ('SyntaxError', "'(' was never closed", 2, 7, '  y = (', 2, 0),
    'a def': ('SyntaxError', "'(' was never closed", 1, 6, 'def f(', 1, 0),
    'items on three lines': ('SyntaxError', "'(' was never closed", 1, 5, 'x = (1,', 1, 0),
    'four lines after it': ('SyntaxError', "'(' was never closed", 1, 5, 'x = (', 1, 0),
    'a call with strings': ('SyntaxError', "'(' was never closed", 1, 6, 'print("a",', 1, 0),
    'the last line': ('SyntaxError', "'(' was never closed", 1, 5, 'x = (\n', 1, 0),
    'the last line, no newline': ('SyntaxError', "'(' was never closed", 1, 5, 'x = (\n', 1, 0),
    'the last line, a comment on it': ('SyntaxError', "'(' was never closed", 1, 5, 'x = (  # c\n', 1, 0),
    'the last line, not the first': ('SyntaxError', "'(' was never closed", 2, 5, 'x = (\n', 2, 0),
    'the last line, the inner bracket': ('SyntaxError', "'[' was never closed", 2, 3, '  [\n', 2, 0),
    'the last line, indented': ('SyntaxError', "'(' was never closed", 2, 7, '  y = (\n', 2, 0),
    'eval: a later line': ('SyntaxError', "'(' was never closed", 1, 1, '(', 1, 0),
    'eval: a blank line after it': ('SyntaxError', "'(' was never closed", 1, 1, '(', 1, 0),
    'eval: a call': ('SyntaxError', "'(' was never closed", 1, 2, 'f(a,', 1, 0),
    'eval: the last line': ('SyntaxError', "'(' was never closed", 1, 1, '(\n', 1, 0),
    'eval: the last line, no newline': ('SyntaxError', "'(' was never closed", 1, 1, '(', 1, 0),
    'single: a later line': ('SyntaxError', "'(' was never closed", 1, 1, '(', 1, 0),
    'single: a later line, no newline': ('SyntaxError', "'(' was never closed", 1, 1, '(', 1, 0),
    'single: the last line': ('SyntaxError', "'[' was never closed", 1, 1, '[\n', 1, 0),
    'single: the last line, no newline': ('SyntaxError', "'(' was never closed", 1, 1, '(', 1, 0),
    'the traceback shows the line and one caret under the bracket': ['    y = (\n', '        ^\n'],
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
