"""A dictionary's own error, in an expression right after another one (#3605).

Where two expressions stand side by side, CPython's error pass parses the
second one for its missing-comma rule, with the error rules off, inside
brackets or not.  A dictionary display raises its own errors even so: a value
missing after the colon, a starred value, a key with no colon.  So ``1 {b: }``
is "expression expected after dictionary key and ':'", where Grail said plain
"invalid syntax" at the brace.

An error of any other kind stays hidden there: ``1 {b: c d}`` is plain invalid
syntax.  And so does a dictionary's, where CPython does not read it: after
``foo a if b else c`` the ``c`` has been read already, and is not read again.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def error_of(src, mode='exec'):
    try:
        compile(src + '\n', '<test>', mode)
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)
    return 'compiled'


CASES = {
    # After another expression, in brackets or not.
    '1 {b: }': '1 {b: }',
    'foo {b: }': 'foo {b: }',
    'foo.y {b: }': 'foo.y {b: }',
    'f() {b: }': 'f() {b: }',
    'x = 1 {b: }': 'x = 1 {b: }',
    'return 1 {b: }': 'return 1 {b: }',
    'if 1 {b: }: pass': 'if 1 {b: }: pass',
    'a if b else c {b: }': 'a if b else c {b: }',
    'lambda: a {b: }': 'lambda: a {b: }',
    'f(1 {b: })': 'f(1 {b: })',
    '[1 {b: }]': '[1 {b: }]',
    'del 1 {b: }': 'del 1 {b: }',
    "foo 's' {b: }": "foo 's' {b: }",
    'foo bar {b: }': 'foo bar {b: }',
    'print 1 {b: }': 'print 1 {b: }',
    "'s' {b: }": "'s' {b: }",
    'f"{1 {b: }}"': 'f"{1 {b: }}"',
    # The three errors, and where in the dictionary they are.
    '1 {b: *c}': '1 {b: *c}',
    '1 {b: c, d}': '1 {b: c, d}',
    '1 {b: c, d: }': '1 {b: c, d: }',
    '1 {**b, c: }': '1 {**b, c: }',
    '1 {b: {c: }}': '1 {b: {c: }}',
    # However deep in the second expression.
    '1 [{b: }]': '1 [{b: }]',
    '1 -{b: }': '1 -{b: }',
    'f(1 g({b: }))': 'f(1 g({b: }))',
    '1 {b: } + c': '1 {b: } + c',
    '1 {b: } {c: *d}': '1 {b: } {c: *d}',
    # Not read: a third expression, or one with no expression before it.
    '1 2 {b: }': '1 2 {b: }',
    '1 a, {b: }': '1 a, {b: }',
    'class C {b: }': 'class C {b: }',
    'import a {b: }': 'import a {b: }',
    '[a for a in b {b: }]': '[a for a in b {b: }]',
    # Already read, with the rules off.
    'foo a if b else c {b: }': 'foo a if b else c {b: }',
    'foo lambda: a {b: }': 'foo lambda: a {b: }',
    'print a if b else c {b: }': 'print a if b else c {b: }',
    "f('s' [foo {b: }])": "f('s' [foo {b: }])",
    "foo f's' {b: }": "foo f's' {b: }",
    # Any other error in it stays hidden.
    '1 {b: c d}': '1 {b: c d}',
    '1 {b: c d, e: }': '1 {b: c d, e: }',
    '1 {b, c: }': '1 {b, c: }',
    'print {b: c d}': 'print {b: c d}',
    "print f's' [b c]": "print f's' [b c]",
    'print [b c]': 'print [b c]',
    '1 {b: c}': '1 {b: c}',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    '1 {b: }': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 5, 1, 6),
    'foo {b: }': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 7, 1, 8),
    'foo.y {b: }': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 9, 1, 10),
    'f() {b: }': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 7, 1, 8),
    'x = 1 {b: }': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 9, 1, 10),
    'return 1 {b: }': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 12, 1, 13),
    'if 1 {b: }: pass': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 8, 1, 9),
    'a if b else c {b: }': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 17, 1, 18),
    'lambda: a {b: }': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 13, 1, 14),
    'f(1 {b: })': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 7, 1, 8),
    '[1 {b: }]': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 6, 1, 7),
    'del 1 {b: }': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 9, 1, 10),
    "foo 's' {b: }": ('SyntaxError', "expression expected after dictionary key and ':'", 1, 11, 1, 12),
    'foo bar {b: }': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 11, 1, 12),
    'print 1 {b: }': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 11, 1, 12),
    "'s' {b: }": ('SyntaxError', "expression expected after dictionary key and ':'", 1, 7, 1, 8),
    'f"{1 {b: }}"': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 8, 1, 9),
    '1 {b: *c}': ('SyntaxError', 'cannot use a starred expression in a dictionary value', 1, 7, 1, 9),
    '1 {b: c, d}': ('SyntaxError', "':' expected after dictionary key", 1, 10, 1, 0),
    '1 {b: c, d: }': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 11, 1, 12),
    '1 {**b, c: }': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 10, 1, 11),
    '1 {b: {c: }}': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 9, 1, 10),
    '1 [{b: }]': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 6, 1, 7),
    '1 -{b: }': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 6, 1, 7),
    'f(1 g({b: }))': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 9, 1, 10),
    '1 {b: } + c': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 5, 1, 6),
    '1 {b: } {c: *d}': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 5, 1, 6),
    '1 2 {b: }': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    '1 a, {b: }': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    'class C {b: }': ('SyntaxError', 'invalid syntax', 1, 9, 1, 10),
    'import a {b: }': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    '[a for a in b {b: }]': ('SyntaxError', 'invalid syntax', 1, 15, 1, 16),
    'foo a if b else c {b: }': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'foo lambda: a {b: }': ('SyntaxError', 'invalid syntax', 1, 5, 1, 11),
    'print a if b else c {b: }': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 20),
    "f('s' [foo {b: }])": ('SyntaxError', 'invalid syntax', 1, 12, 1, 13),
    "foo f's' {b: }": ('SyntaxError', "expression expected after dictionary key and ':'", 1, 12, 1, 13),
    '1 {b: c d}': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    '1 {b: c d, e: }': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    '1 {b, c: }': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    'print {b: c d}': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    "print f's' [b c]": ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 11),
    'print [b c]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11),
    '1 {b: c}': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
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
