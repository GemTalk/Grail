"""A match subject that starts with a star and has no comma after it.

CPython's grammar (Grammar/python.gram, 3.14):

    match_stmt:            "match" subject_expr ':' NEWLINE INDENT case_block+ DEDENT
                         | invalid_match_stmt
    subject_expr:          star_named_expression ',' star_named_expressions?
                         | named_expression
    star_named_expression: '*' bitwise_or | named_expression

A star is a subject only in a tuple, so ``*a`` must be followed by a comma.
Without one, match_stmt fails and the line is read again as an expression
statement, in which ``match`` is a name and the star multiplies: ``match *a
b:`` is invalid syntax at the ``b``, where ``match * a`` ends.  Grail
treated any line that started with ``match`` and ended with a colon as a
match statement, and refused the star as a subject: invalid syntax at the
star, whatever followed (#3295).

A ``not`` after the star is no bitwise_or, so ``match *not a, b:`` is no
match statement either, and its error is the expression statement's:
``'not' after an operator must be parenthesized``.

The controls keep what already agreed: a starred subject in a tuple, which
is a match statement, with or without brackets, a line break or a second
star; such a line with no colon, or with a statement after the colon, which
Grail never read as a match statement; and a star before a lambda in a
tuple, which is plain invalid syntax at the lambda.

Not covered: the rows whose expression statement is annotated, ``match *a:``
and ``match *a | b:``, are #3424 (Grail reports the error after the colon,
CPython at it), and ``match *a := 1:`` is #3255 (a walrus whose target is
not a name).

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


def match(subject, tail=':\n case 1:\n  pass\n'):
    return 'match ' + subject + tail


CASES = {
    # A star with no comma after it: the line is an expression statement.
    'a star then a name': match('*a b'),
    'a star then two names': match('*a b c'),
    'a star then a number': match('*a 1'),
    'a star then a string': match('*a "s"'),
    'a star then if': match('*a if b'),
    'a star then a conditional then if': match('*a if b else c if d'),
    'a star then for': match('*a for a in b'),
    'a star then an equals': match('*a = 1'),
    'a star then as': match('*a as b'),
    'a star then a lambda': match('*a lambda: 1'),
    'a star then a semicolon': match('*a;'),
    'a star then a semicolon and a name': match('*a; b'),
    'a star then not': match('*not a'),
    'a star then not in a tuple, which is no subject': match('*not a, b'),
    'a star then a name at the end of the input': match('*a b', ':\n'),
    'a star then a name in a def': 'def f():\n match *a b:\n  case 1:\n   pass\n',
    'a star then a name after a statement': 'x = 1\nmatch *a b:\n case 1:\n  pass\n',
    'a star then an equals in a def': 'def f():\n match *a = 1:\n  case 1:\n   pass\n',

    # Controls.
    'a star in a tuple': match('*a, b'),
    'a star then a comma': match('*a,'),
    'a star second in a tuple': match('a, *b'),
    'two stars in a tuple': match('*a, *b'),
    'a star then a bar in a tuple': match('*a | b, c'),
    'a star then a space in a tuple': match('* a, b'),
    'a star then a line break in a tuple': match('*\\\na, b'),
    'a line break before the comma': match('*a\\\n, b'),
    'a starred walrus in brackets in a tuple': match('*(a := 1), b'),
    'a star in a bracketed tuple': match('(*a, b)'),
    'a star in a list': match('[*a]'),
    'a star then a name, a statement after the colon': match('*a b', ': pass\n'),
    'a star in a tuple, a statement after the colon': match('*a, b', ': pass\n'),
    'a star in a tuple at the end of the input': match('*a, b', ':\n'),
    'a star then a lambda in a tuple': match('*lambda: a, b'),
    'a star with no colon': match('*a', '\n'),
    'a star then a name with no colon': match('*a b', '\n'),
    'a star in a tuple with no colon': match('*a, b', '\n'),
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}


def subject(a, b):
    match *a, b:
        case (1, 2, 3):
            return 'three'
        case (x, y):
            return ('two', x, y)
    return 'other'


RESULTS['a starred tuple subject matches at run time'] = [
    subject([1, 2], 3), subject([4], 5), subject([], 6), subject([7, 8, 9], 0),
]

ns = {'match': 6, 'a': 7}
exec('r = match *a\nmatch *a\n', ns)
RESULTS['match then a star is a product at run time'] = ns['r']


EXPECTED = {
    'a star then a name': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'a star then two names': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'a star then a number': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'a star then a string': ('SyntaxError', 'invalid syntax', 1, 10, 1, 13),
    'a star then if': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'a star then a conditional then if': ('SyntaxError', 'invalid syntax', 1, 26, 1, 27),
    'a star then for': ('SyntaxError', 'invalid syntax', 1, 10, 1, 13),
    'a star then an equals': ('SyntaxError', "cannot assign to expression here. Maybe you meant '==' instead of '='?", 1, 1, 1, 9),
    'a star then as': ('SyntaxError', 'invalid syntax', 1, 10, 1, 12),
    'a star then a lambda': ('SyntaxError', 'invalid syntax', 1, 10, 1, 16),
    'a star then a semicolon': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'a star then a semicolon and a name': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'a star then not': ('SyntaxError', "'not' after an operator must be parenthesized", 1, 8, 1, 13),
    'a star then not in a tuple, which is no subject': ('SyntaxError', "'not' after an operator must be parenthesized", 1, 8, 1, 13),
    'a star then a name at the end of the input': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'a star then a name in a def': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'a star then a name after a statement': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a star then an equals in a def': ('SyntaxError', "cannot assign to expression here. Maybe you meant '==' instead of '='?", 2, 2, 2, 10),
    'a star in a tuple': 'compiled',
    'a star then a comma': 'compiled',
    'a star second in a tuple': 'compiled',
    'two stars in a tuple': 'compiled',
    'a star then a bar in a tuple': 'compiled',
    'a star then a space in a tuple': 'compiled',
    'a star then a line break in a tuple': 'compiled',
    'a line break before the comma': 'compiled',
    'a starred walrus in brackets in a tuple': 'compiled',
    'a star in a bracketed tuple': 'compiled',
    'a star in a list': 'compiled',
    'a star then a name, a statement after the colon': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'a star in a tuple, a statement after the colon': ('SyntaxError', 'invalid syntax', 1, 14, 1, 18),
    'a star in a tuple at the end of the input': ('IndentationError', "expected an indented block after 'match' statement on line 1", 1, 13, 1, -1),
    'a star then a lambda in a tuple': ('SyntaxError', 'invalid syntax', 1, 8, 1, 14),
    'a star with no colon': 'compiled',
    'a star then a name with no colon': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'a star in a tuple with no colon': 'compiled',
    'a starred tuple subject matches at run time': ['three', ('two', 4, 5), 'other', 'other'],
    'match then a star is a product at run time': 42,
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
