"""A ``try`` with no handler is reported at the token after its body, where CPython reports it.

CPython's ``invalid_try_stmt`` raises "expected 'except' or 'finally' block"
with RAISE_SYNTAX_ERROR once its lookahead ``!('except' | 'finally')`` has read
the token after the body.  So the error is at that token, the last one read
(Parser/pegen_errors.c, _PyPegen_raise_error):

- an ordinary token is the error's span: ``try:\\n  pass\\nx = 1\\n`` is at the
  ``x``, and an ``else`` or a second ``try`` is the same.  Blank and comment
  lines between are not tokens.
- a DEDENT, where the try ends the block around it too, has no column: the
  error is after the indentation of the line it returns to, with an
  end_offset of -1.
- at the end of the input it is after the last character of the last line
  read, a blank or comment line included, with an end_offset of -1.

Grail walked back to the newline ending the body whatever followed it, which
is right only where the input ends on the body's last line (#3231).

The two ``unexpected unindent`` cases are controls for the placement at a
DEDENT, which that error shares.

A bracket the next statement never closes does not move the error:
``try:\\n  pass\\nx = (\\n`` is the missing handler at the ``x``, because
CPython reports the bracket only when the error is on a later line than the
bracket (#3244, #3341).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
import traceback


def error_of(src, mode='exec'):
    try:
        compile(src, '?', mode)
        return 'compiled'
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.text, e.end_lineno, e.end_offset)


def rendered(src):
    try:
        compile(src, '?', 'exec')
        return 'compiled'
    except SyntaxError as e:
        return traceback.format_exception_only(e)[1:-1]


CASES = {
    # The next token is an ordinary one: the error is its span.
    'a statement after the body': 'try:\n  pass\nx = 1\n',
    'blank lines before the statement': 'try:\n  pass\n\n\nx = 1\n',
    'a comment line before the statement': 'try:\n  pass\n# c\nx = 1\n',
    'an indented comment line before the statement': 'try:\n  pass\n  # c\nx = 1\n',
    'a comment ending the body': 'try:\n  pass  # c\nx = 1\n',
    'a line continuation before the statement': 'try:\n  pass\n\\\nx = 1\n',
    'a statement with no newline': 'try:\n  pass\nx',
    'inside a function': 'def f():\n  try:\n    pass\n  x = 1\n',
    'inside a class': 'class C:\n  try:\n    pass\n  def g(self): pass\n',
    'inside an async function': 'async def f():\n  try:\n    pass\n  await x\n',
    'an else': 'try:\n  pass\nelse:\n  pass\n',
    'an elif': 'try:\n  pass\nelif x:\n  pass\n',
    'a second try': 'try:\n  pass\ntry:\n  pass\nfinally:\n  pass\n',
    'a body ending in a nested block': 'try:\n  if 1:\n    pass\nx = 1\n',
    'an invalid character': 'try:\n  pass\n$\n',
    'an incomplete statement': 'try:\n  pass\nx = 1 +\n',
    'a tab-indented body': 'try:\n\tpass\nx = 1\n',
    'CRLF line ends': 'try:\r\n  pass\r\nx = 1\r\n',
    'a one-line body, then a statement': 'try: pass\nx = 1\n',
    'a one-line body of two statements': 'try: pass; x = 1\ny\n',

    # The next token is a DEDENT: the line it returns to, its indentation, -1.
    'a function ending with the try': 'def f():\n  try:\n    pass\nx = 1\n',
    'two blocks ending with the try': 'if 1:\n  if 1:\n    try:\n      pass\nx = 1\n',
    'two blocks, one ending with the try': 'if 1:\n  if 1:\n    try:\n      pass\n  x = 1\n',
    'a while ending with the try, then else': 'while 1:\n  try:\n    pass\nelse:\n  pass\n',

    # The end of the input: the end of the last line read, -1.
    'the end of the input': 'try:\n  pass\n',
    'the end of the input, no newline': 'try:\n  pass',
    'a one-line body at the end': 'try: pass\n',
    'a one-line body at the end, no newline': 'try: pass',
    'a function ending with the try at the end': 'def f():\n  try:\n    pass\n',
    'a nested block at the end': 'try:\n  if 1:\n    pass\n',
    'a blank line at the end': 'try:\n  pass\n\n',
    'a line of blanks at the end': 'try:\n  pass\n  \n',
    'a comment line at the end': 'try:\n  pass\n# c\n',
    'a comment line at the end, no newline': 'try:\n  pass\n# c',

    # A tokenizer or indentation error after the body is still the one raised.
    'an unmatched bracket after the body': 'try:\n  pass\n)\n',
    'an unterminated string after the body': 'try:\n  pass\n"abc\n',
    'an unexpected indent after the body': 'try:\n  pass\n   x = 1\n',
    'an except with no colon': 'try:\n  pass\nexcept\n',

    # Controls: the unindent error, placed at a DEDENT the same way.
    'unexpected unindent': 'if x:\n  @d\ny = 1\n',
    'unexpected unindent at the end': 'if x:\n  @d\n',
    'a bracket the next statement never closes': 'try:\n  pass\nx = (\n',

    # Controls: tries that have their handler.
    'valid, except': 'try:\n  pass\nexcept E:\n  pass\nx = 1\n',
    'valid, finally': 'try:\n  pass\n\n# c\nfinally:\n  pass\n',
    'valid, except star': 'try:\n  pass\nexcept* E:\n  pass\n',
    'valid, one-line bodies': 'try: pass\nexcept: pass\nelse: pass\nfinally: pass\n',
}

SINGLE = {
    'single input, the end of the input': 'try:\n  pass\n',
    'single input, a statement after the body': 'try:\n  pass\nx = 1\n',
    'single input, a blank line at the end': 'try:\n  pass\n\n',
}

RESULTS = {name: error_of(src) for name, src in CASES.items()}
for name, src in SINGLE.items():
    RESULTS[name] = error_of(src, 'single')

RESULTS['a statement after the body, rendered'] = rendered('try:\n  pass\nx = 1\n')
RESULTS['a function ending with the try, rendered'] = rendered('def f():\n  try:\n    pass\nx = 1\n')

EXPECTED = {
    'a statement after the body': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, 'x = 1\n', 3, 2),
    'blank lines before the statement': ('SyntaxError', "expected 'except' or 'finally' block", 5, 1, 'x = 1\n', 5, 2),
    'a comment line before the statement': ('SyntaxError', "expected 'except' or 'finally' block", 4, 1, 'x = 1\n', 4, 2),
    'an indented comment line before the statement': ('SyntaxError', "expected 'except' or 'finally' block", 4, 1, 'x = 1\n', 4, 2),
    'a comment ending the body': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, 'x = 1\n', 3, 2),
    'a line continuation before the statement': ('SyntaxError', "expected 'except' or 'finally' block", 4, 1, 'x = 1\n', 4, 2),
    'a statement with no newline': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, 'x\n', 3, 2),
    'inside a function': ('SyntaxError', "expected 'except' or 'finally' block", 4, 3, '  x = 1\n', 4, 4),
    'inside a class': ('SyntaxError', "expected 'except' or 'finally' block", 4, 3, '  def g(self): pass\n', 4, 6),
    'inside an async function': ('SyntaxError', "expected 'except' or 'finally' block", 4, 3, '  await x\n', 4, 8),
    'an else': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, 'else:\n', 3, 5),
    'an elif': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, 'elif x:\n', 3, 5),
    'a second try': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, 'try:\n', 3, 4),
    'a body ending in a nested block': ('SyntaxError', "expected 'except' or 'finally' block", 4, 1, 'x = 1\n', 4, 2),
    'an invalid character': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, '$\n', 3, 2),
    'an incomplete statement': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, 'x = 1 +\n', 3, 2),
    'a tab-indented body': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, 'x = 1\n', 3, 2),
    'CRLF line ends': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, 'x = 1\n', 3, 2),
    'a one-line body, then a statement': ('SyntaxError', "expected 'except' or 'finally' block", 2, 1, 'x = 1\n', 2, 2),
    'a one-line body of two statements': ('SyntaxError', "expected 'except' or 'finally' block", 2, 1, 'y\n', 2, 2),
    'a function ending with the try': ('SyntaxError', "expected 'except' or 'finally' block", 4, 0, 'x = 1\n', 4, -1),
    'two blocks ending with the try': ('SyntaxError', "expected 'except' or 'finally' block", 5, 0, 'x = 1\n', 5, -1),
    'two blocks, one ending with the try': ('SyntaxError', "expected 'except' or 'finally' block", 5, 2, '  x = 1\n', 5, -1),
    'a while ending with the try, then else': ('SyntaxError', "expected 'except' or 'finally' block", 4, 0, 'else:\n', 4, -1),
    'the end of the input': ('SyntaxError', "expected 'except' or 'finally' block", 2, 7, '  pass\n', 2, -1),
    'the end of the input, no newline': ('SyntaxError', "expected 'except' or 'finally' block", 2, 7, '  pass\n', 2, -1),
    'a one-line body at the end': ('SyntaxError', "expected 'except' or 'finally' block", 1, 10, 'try: pass\n', 1, -1),
    'a one-line body at the end, no newline': ('SyntaxError', "expected 'except' or 'finally' block", 1, 10, 'try: pass\n', 1, -1),
    'a function ending with the try at the end': ('SyntaxError', "expected 'except' or 'finally' block", 3, 9, '    pass\n', 3, -1),
    'a nested block at the end': ('SyntaxError', "expected 'except' or 'finally' block", 3, 9, '    pass\n', 3, -1),
    'a blank line at the end': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, '\n', 3, -1),
    'a line of blanks at the end': ('SyntaxError', "expected 'except' or 'finally' block", 3, 3, '  \n', 3, -1),
    'a comment line at the end': ('SyntaxError', "expected 'except' or 'finally' block", 3, 4, '# c\n', 3, -1),
    'a comment line at the end, no newline': ('SyntaxError', "expected 'except' or 'finally' block", 3, 4, '# c\n', 3, -1),
    'an unmatched bracket after the body': ('SyntaxError', "unmatched ')'", 3, 1, ')', 3, 1),
    'an unterminated string after the body': ('SyntaxError', 'unterminated string literal (detected at line 3)', 3, 1, '"abc', 3, 1),
    'an unexpected indent after the body': ('IndentationError', 'unexpected indent', 3, 3, '   x = 1\n', 3, -1),
    'an except with no colon': ('SyntaxError', "expected ':'", 3, 7, 'except\n', 3, 8),
    'unexpected unindent': ('IndentationError', 'unexpected unindent', 3, 0, 'y = 1\n', 3, -1),
    'unexpected unindent at the end': ('IndentationError', 'unexpected unindent', 2, 5, '  @d\n', 2, -1),
    'a bracket the next statement never closes': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, 'x = (\n', 3, 2),
    'valid, except': 'compiled',
    'valid, finally': 'compiled',
    'valid, except star': 'compiled',
    'valid, one-line bodies': 'compiled',
    'single input, the end of the input': ('SyntaxError', "expected 'except' or 'finally' block", 2, 7, '  pass\n', 2, -1),
    'single input, a statement after the body': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, 'x = 1\n', 3, 2),
    'single input, a blank line at the end': ('SyntaxError', "expected 'except' or 'finally' block", 3, 1, '\n', 3, -1),
    'a statement after the body, rendered': ['    x = 1\n', '    ^\n'],
    'a function ending with the try, rendered': ['    x = 1\n'],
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
