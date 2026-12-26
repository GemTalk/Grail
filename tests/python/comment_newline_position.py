"""An error at the end of a line that ends in a comment starts at the ``#``.

CPython's C tokenizer (``tok_get_normal_mode``, Parser/lexer/lexer.c) sets
the token's start after skipping the blanks, then skips the comment, so the
NEWLINE that ends the line begins at the ``#``: ``x = 1 +  # c`` is invalid
syntax over ``# c`` and its newline.  Grail started that NEWLINE at the
newline itself, so every error placed on it moved right by the comment
(#3219).

Not moved:

- a comment on a line of its own, which makes no NEWLINE at all;
- a comment inside brackets, where the line ends in no NEWLINE either;
- with type comments asked for, a ``# type:`` comment, which is a token of
  its own (TYPE_COMMENT, or a TYPE_IGNORE the parser skips), so the NEWLINE
  starts after it;
- the end of input with no newline in single and eval input, which CPython
  reports at column 0;
- a ``try`` body with no handler, which CPython reports at the newline
  itself.

Single input may still end in a comment after its statement, and text after
that is ``multiple statements found`` over the comment and its newline.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import ast
import sys
import traceback


def error_of(src, mode='exec'):
    try:
        compile(src, '?', mode)
        return 'compiled'
    except SyntaxError as e:
        return (e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)


def type_comment_error_of(src):
    try:
        ast.parse(src, type_comments=True)
        return 'parsed'
    except SyntaxError as e:
        return (e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)


def rendered(src):
    try:
        compile(src, '?', 'exec')
        return 'compiled'
    except SyntaxError as e:
        return traceback.format_exception_only(e)[1:-1]


CASES = {
    # Moved: the NEWLINE starts at the ``#``.
    'after an operator': 'x = 1 +  # c\n',
    'after a dot': 'x = a.  # c\n',
    'after import': 'import  # c\n',
    'after from ... import': 'from a import  # c\n',
    'expected a colon after if': 'if x  # c\n    pass\n',
    'expected a colon after def': 'def f()  # c\n    pass\n',
    'with no space before the comment': 'x = 1 +# c\n',
    'an empty comment': 'x = 1 +  #\n',
    'a comment that looks like a type comment': 'x = 1 +  # type: int\n',
    'followed by another line': 'x = 1 +  # c\ny = 2\n',
    'after for ... in': 'for x in  # c\n  pass\n',
    'on a continuation line': 'x = 1 + \\\n  # c\n',
    'after lambda': 'lambda  # c\n',
    'after an assignment': 'x =  # c\n',
    'after del': 'del  # c\n',
    'after with': 'with  # c\n  pass\n',
    'after a tab': 'x = 1 +\t# c\n',
    'a CRLF line': 'x = 1 +  # c\r\n',
    'in an indented block': 'if x:\n  y = 1 +  # c\n',
    'after a non-ASCII string': 'x = "\u00e9" +  # c\n',
    'exec input with no newline': 'x = 1 +  # c',
    'import, exec input with no newline': 'import  # c',

    # Not moved.
    'inside brackets': 'x = [1,\n  2 +  # c\n]\n',
    'inside a call': 'f(**  # c\n)\n',
    'an unclosed bracket': 'x = (1  # c\n',
    'a legacy print': 'print 1  # c\n',
    'return outside a function': 'return  # c\n',
    'a conditional with no else': 'x = 1 if 2  # c\n',
    'a block with no indentation': 'if 1:\npass  # c\n',
    'an unexpected indent': 'x = 1  # c\n  y\n',
    'with no comment': 'x = 1 +\n',
    'try with no handler, at the end of the input': 'try:\n  pass  # c\n',
    'try with no handler, in a nested block': 'try:\n  if x:\n    pass  # c\n',
}

RESULTS = {name: error_of(src) for name, src in CASES.items()}

RESULTS['single input'] = error_of('x = 1 +  # c\n', 'single')
RESULTS['single input with no newline'] = error_of('x = 1 +  # c', 'single')
RESULTS['eval input'] = error_of('1 +  # c\n', 'eval')
RESULTS['eval input with no newline'] = error_of('1 +  # c', 'eval')
RESULTS['import, single input with no newline'] = error_of('import  # c', 'single')
RESULTS['single input, a comment after the statement'] = error_of('x = 1  # c\n', 'single')
RESULTS['single input, a comment and a blank line'] = error_of('x = 1  # c\n\n', 'single')
RESULTS['single input, a comment line after the statement'] = error_of('x = 1  # c\n# d\n', 'single')
RESULTS['single input, a comment after a semicolon'] = error_of('x = 1;  # c\n', 'single')
RESULTS['single input, a comment and another statement'] = error_of('x = 1  # c\ny = 2\n', 'single')
RESULTS['single input, an empty comment and another statement'] = error_of('x = 1  #\ny\n', 'single')
RESULTS['single input, a comment on a continuation line'] = error_of('x = 1 \\\n  # c\ny\n', 'single')

TYPE_COMMENT_CASES = {
    'type comments, an ordinary comment': 'x = 1 +  # c\n',
    'type comments, a comment that is not one': 'x = 1 +  # typo\n',
    'type comments, a type comment': 'x = 1 +  # type: int\n',
    'type comments, a type comment with no blank': 'x = 1 +  # type:int\n',
    'type comments, a type comment before a colon': 'if x  # type: int\n  pass\n',
    'type comments, type: ignore': 'x = 1 +  # type: ignore\n',
    'type comments, type: ignore with a tag': 'x = 1 +  # type: ignore[x]\n',
    'type comments, import before type: ignore': 'import  # type: ignore\n',
    'type comments, import before a comment': 'import  # c\n',
}

for name, src in TYPE_COMMENT_CASES.items():
    RESULTS[name] = type_comment_error_of(src)

RESULTS['after an operator, rendered'] = rendered('x = 1 +  # c\n')
RESULTS['expected a colon, rendered'] = rendered('if x  # c\n    pass\n')


EXPECTED = {
    'after an operator': ('invalid syntax', 1, 10, 1, 14),
    'after a dot': ('invalid syntax', 1, 9, 1, 13),
    'after import': ("Expected one or more names after 'import'", 1, 9, 1, 12),
    'after from ... import': ("Expected one or more names after 'import'", 1, 16, 1, 19),
    'expected a colon after if': ("expected ':'", 1, 7, 1, 11),
    'expected a colon after def': ("expected ':'", 1, 10, 1, 14),
    'with no space before the comment': ('invalid syntax', 1, 8, 1, 12),
    'an empty comment': ('invalid syntax', 1, 10, 1, 12),
    'a comment that looks like a type comment': ('invalid syntax', 1, 10, 1, 22),
    'followed by another line': ('invalid syntax', 1, 10, 1, 14),
    'after for ... in': ('invalid syntax', 1, 11, 1, 15),
    'on a continuation line': ('invalid syntax', 2, 3, 2, 7),
    'after lambda': ('invalid syntax', 1, 9, 1, 13),
    'after an assignment': ('invalid syntax', 1, 6, 1, 10),
    'after del': ('invalid syntax', 1, 6, 1, 10),
    'after with': ('invalid syntax', 1, 7, 1, 11),
    'after a tab': ('invalid syntax', 1, 9, 1, 13),
    'a CRLF line': ('invalid syntax', 1, 10, 1, 14),
    'in an indented block': ('invalid syntax', 2, 12, 2, 16),
    'after a non-ASCII string': ('invalid syntax', 1, 12, 1, 16),
    'exec input with no newline': ('invalid syntax', 1, 10, 1, 14),
    'import, exec input with no newline': ("Expected one or more names after 'import'", 1, 9, 1, 12),
    'inside brackets': ('invalid syntax', 3, 1, 3, 2),
    'inside a call': ('invalid syntax', 2, 1, 2, 2),
    'an unclosed bracket': ("'(' was never closed", 1, 5, 1, 0),
    'a legacy print': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 8),
    'return outside a function': ("'return' outside function", 1, 1, 1, 7),
    'a conditional with no else': ("expected 'else' after 'if' expression", 1, 5, 1, 11),
    'a block with no indentation': ("expected an indented block after 'if' statement on line 1", 2, 1, 2, 5),
    'an unexpected indent': ('unexpected indent', 2, 2, 2, -1),
    'with no comment': ('invalid syntax', 1, 8, 1, 9),
    'try with no handler, at the end of the input': ("expected 'except' or 'finally' block", 2, 12, 2, -1),
    'try with no handler, in a nested block': ("expected 'except' or 'finally' block", 3, 14, 3, -1),
    'single input': ('invalid syntax', 1, 10, 1, 14),
    'single input with no newline': ('invalid syntax', 1, 0, 1, 0),
    'eval input': ('invalid syntax', 1, 6, 1, 10),
    'eval input with no newline': ('invalid syntax', 1, 0, 1, 0),
    'import, single input with no newline': ("Expected one or more names after 'import'", 1, 0, 1, 11),
    'single input, a comment after the statement': 'compiled',
    'single input, a comment and a blank line': 'compiled',
    'single input, a comment line after the statement': 'compiled',
    'single input, a comment after a semicolon': 'compiled',
    'single input, a comment and another statement': ('multiple statements found while compiling a single statement', 1, 8, 1, 12),
    'single input, an empty comment and another statement': ('multiple statements found while compiling a single statement', 1, 8, 1, 10),
    'single input, a comment on a continuation line': ('multiple statements found while compiling a single statement', 2, 3, 2, 7),
    'type comments, an ordinary comment': ('invalid syntax', 1, 10, 1, 14),
    'type comments, a comment that is not one': ('invalid syntax', 1, 10, 1, 17),
    'type comments, a type comment': ('invalid syntax', 1, 18, 1, 21),
    'type comments, a type comment with no blank': ('invalid syntax', 1, 17, 1, 20),
    'type comments, a type comment before a colon': ('invalid syntax', 1, 15, 1, 18),
    'type comments, type: ignore': ('invalid syntax', 1, 24, 1, 25),
    'type comments, type: ignore with a tag': ('invalid syntax', 1, 27, 1, 28),
    'type comments, import before type: ignore': ("Expected one or more names after 'import'", 1, 23, 1, 23),
    'type comments, import before a comment': ("Expected one or more names after 'import'", 1, 9, 1, 12),
    'after an operator, rendered': ['    x = 1 +  # c\n', '             ^^^\n'],
    'expected a colon, rendered': ['    if x  # c\n', '          ^^^\n'],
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
