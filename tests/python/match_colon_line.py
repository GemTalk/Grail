"""Where a match line that ends without its colon is ``expected ':'``.

CPython's invalid_match_stmt is ``"match" subject_expr NEWLINE``, which raises
``expected ':'``.  It is an alternative of match_stmt, and match_stmt is tried
only where ``match`` opens its line: after a semicolon only a simple statement
can follow, and a one-line suite is simple statements.  There the line is the
name ``match`` and then a second expression, and CPython reports ``invalid
syntax`` at the second expression's first token.

A subject can end with a comma (``subject_expr: star_named_expression ','
star_named_expressions? | named_expression``): the elements after it are
optional, so ``match a,`` at the end of a line is a match statement missing
its colon, as ``match a, b`` is.

Grail gave ``expected ':'`` wherever the line continued with a subject, and
``invalid syntax`` after a subject ending in a comma (#3476).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def error_of(src):
    try:
        compile(src, '<test>', 'exec')
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)
    return 'compiled'


CASES = {
    # Lines that compile.
    'a match statement': 'match a:\n    case 1: pass',
    'a subject with a trailing comma': 'match a,:\n    case 1: pass',
    'match as a name after a semicolon': 'x = 1; match = 2',
    'a call of match in a one-line suite': 'if x: match(a)',
    'a star after match is a multiplication': 'match *a, b,',
    'a star after match, one element': 'match *a,',
    'a minus after a semicolon is a subtraction': 'x = 1; match -a',
    'a bracket after a semicolon is a subscript': 'x = 1; match [a]',
    # Match opens its line and the line ends after the subject.
    'a name': 'match a',
    'a tuple': 'match a, b',
    'an attribute': 'match a.b',
    'a walrus': 'match a := 1',
    'a lambda': 'match lambda: 0',
    'at the end of the input': 'match a\n',
    'in a function': 'def f():\n    match a',
    'in a class': 'class C:\n    match a',
    'after a block': 'if 1:\n    pass\nmatch a',
    'before another line': 'match a\nx = 1',
    'in an else block': 'if x:\n    pass\nelse:\n    match a, b',
    # A subject ending in a comma: the elements after it are optional.
    'a trailing comma': 'match a,',
    'two elements and a trailing comma': 'match a, b,',
    'a starred element and a trailing comma': 'match a, *b,',
    'a walrus and a trailing comma': 'match w := a,',
    'a trailing comma in a function': 'def f():\n    match a,',
    'a trailing comma before another line': 'match a,\nx = 1',
    # After a semicolon or in a one-line suite no match_stmt is tried:
    # invalid syntax at the second expression.
    'after a semicolon': 'x = 1; match a',
    'after a semicolon with no space': 'x = 1;match a',
    'after a semicolon, a tuple': 'x = 1; match a, b',
    'after a semicolon, a walrus': 'x = 1; match a := 1',
    'after a semicolon, a lambda': 'x = 1; match lambda: 0',
    'after a semicolon, an attribute': 'x = 1; match a.b',
    'after a semicolon, a string': 'x = 1; match "s"',
    'after a semicolon, a trailing comma': 'x = 1; match a,',
    'after a semicolon, in a function': 'def f():\n    x = 1; match a',
    'in a one-line if': 'if x: match a',
    'in a one-line while': 'while x: match a, b',
    'in a one-line def': 'def f(): match a',
    'in a one-line else': 'if x:\n    pass\nelse: match a',
    'in a one-line suite after a semicolon': 'if x: pass; match a',
    'before a semicolon in a one-line suite': 'if x: match a; y = 1',
    # Where these already agreed.
    'a second name after the subject': 'match a b',
    'after a semicolon, two names': 'x = 1; match a b',
    'a statement after the colon': 'match a: pass',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    'a match statement': 'compiled',
    'a subject with a trailing comma': 'compiled',
    'match as a name after a semicolon': 'compiled',
    'a call of match in a one-line suite': 'compiled',
    'a star after match is a multiplication': 'compiled',
    'a star after match, one element': 'compiled',
    'a minus after a semicolon is a subtraction': 'compiled',
    'a bracket after a semicolon is a subscript': 'compiled',
    'a name': ('SyntaxError', "expected ':'", 1, 8, 1, 9),
    'a tuple': ('SyntaxError', "expected ':'", 1, 11, 1, 12),
    'an attribute': ('SyntaxError', "expected ':'", 1, 10, 1, 11),
    'a walrus': ('SyntaxError', "expected ':'", 1, 13, 1, 14),
    'a lambda': ('SyntaxError', "expected ':'", 1, 16, 1, 17),
    'at the end of the input': ('SyntaxError', "expected ':'", 1, 8, 1, 9),
    'in a function': ('SyntaxError', "expected ':'", 2, 12, 2, 13),
    'in a class': ('SyntaxError', "expected ':'", 2, 12, 2, 13),
    'after a block': ('SyntaxError', "expected ':'", 3, 8, 3, 9),
    'before another line': ('SyntaxError', "expected ':'", 1, 8, 1, 9),
    'in an else block': ('SyntaxError', "expected ':'", 4, 15, 4, 16),
    'a trailing comma': ('SyntaxError', "expected ':'", 1, 9, 1, 10),
    'two elements and a trailing comma': ('SyntaxError', "expected ':'", 1, 12, 1, 13),
    'a starred element and a trailing comma': ('SyntaxError', "expected ':'", 1, 13, 1, 14),
    'a walrus and a trailing comma': ('SyntaxError', "expected ':'", 1, 14, 1, 15),
    'a trailing comma in a function': ('SyntaxError', "expected ':'", 2, 13, 2, 14),
    'a trailing comma before another line': ('SyntaxError', "expected ':'", 1, 9, 1, 10),
    'after a semicolon': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'after a semicolon with no space': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'after a semicolon, a tuple': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'after a semicolon, a walrus': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'after a semicolon, a lambda': ('SyntaxError', 'invalid syntax', 1, 14, 1, 20),
    'after a semicolon, an attribute': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'after a semicolon, a string': ('SyntaxError', 'invalid syntax', 1, 14, 1, 17),
    'after a semicolon, a trailing comma': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'after a semicolon, in a function': ('SyntaxError', 'invalid syntax', 2, 18, 2, 19),
    'in a one-line if': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'in a one-line while': ('SyntaxError', 'invalid syntax', 1, 16, 1, 17),
    'in a one-line def': ('SyntaxError', 'invalid syntax', 1, 16, 1, 17),
    'in a one-line else': ('SyntaxError', 'invalid syntax', 3, 13, 3, 14),
    'in a one-line suite after a semicolon': ('SyntaxError', 'invalid syntax', 1, 19, 1, 20),
    'before a semicolon in a one-line suite': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'a second name after the subject': ('SyntaxError', 'invalid syntax', 1, 9, 1, 10),
    'after a semicolon, two names': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'a statement after the colon': ('SyntaxError', 'invalid syntax', 1, 10, 1, 14),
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
