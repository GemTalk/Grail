"""How far "Missing parentheses in call to 'print'" runs (#3503).

CPython's invalid_legacy_expression is a name and ``star_expressions``, which
takes as many operands as parse and a comma after them.  So the range of
``f(print a, a +)`` ends at the second ``a``, and that of ``f(print a, **b)`` at
the comma, where Grail stopped at the first operand whenever they did not all
parse.  An operand is never a named expression.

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
    # Every operand parses.
    'f(print a, b)': 'f(print a, b)',
    'print a, b,': 'print a, b,',
    'exec a, b': 'exec a, b',
    # The last does not.
    'f(print a, a +)': 'f(print a, a +)',
    'f(print a, a(b +))': 'f(print a, a(b +))',
    'f(print a, *)': 'f(print a, *)',
    'f(print a, *a +)': 'f(print a, *a +)',
    'print a, b +': 'print a, b +',
    'exec a, b, c +': 'exec a, b, c +',
    'x = print a, not': 'x = print a, not',
    # Nothing after the comma is an operand.
    'f(print a, **b)': 'f(print a, **b)',
    'f(print a, yield)': 'f(print a, yield)',
    'f(print a, pass)': 'f(print a, pass)',
    'f(print a, lambda)': 'f(print a, lambda)',
    # A walrus ends them.
    'f(print a, x := 1)': 'f(print a, x := 1)',
    '(print a, x := 1)': '(print a, x := 1)',
    '[print a, b, x := 1]': '[print a, b, x := 1]',
    'f(print a, a.b := 1)': 'f(print a, a.b := 1)',
    '(print a, a.b := 1)': '(print a, a.b := 1)',
    'f(print a, a + 1, x := 1)': 'f(print a, a + 1, x := 1)',
    'f(print a, lambda: 1, x := 1)': 'f(print a, lambda: 1, x := 1)',
    '(print x := 1)': '(print x := 1)',
    # The first does not.
    'print +': 'print +',
    'f(print a +)': 'f(print a +)',
    # An error of its own comes first.
    'f(print a, b c)': 'f(print a, b c)',
    'f(print a, (b c))': 'f(print a, (b c))',
    'f(print a, b if c)': 'f(print a, b if c)',
    'f(print a, {1: })': 'f(print a, {1: })',
    'f(print a, print a)': 'f(print a, print a)',
    # A bracket never closed.
    '(print a, x := 1': '(print a, x := 1',
    'f(print a, b +': 'f(print a, b +',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    'f(print a, b)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 13),
    'print a, b,': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 12),
    'exec a, b': ('SyntaxError', "Missing parentheses in call to 'exec'. Did you mean exec(...)?", 1, 1, 1, 10),
    'f(print a, a +)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 13),
    'f(print a, a(b +))': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 13),
    'f(print a, *)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 11),
    'f(print a, *a +)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 14),
    'print a, b +': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 11),
    'exec a, b, c +': ('SyntaxError', "Missing parentheses in call to 'exec'. Did you mean exec(...)?", 1, 1, 1, 13),
    'x = print a, not': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 5, 1, 13),
    'f(print a, **b)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 11),
    'f(print a, yield)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 11),
    'f(print a, pass)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 11),
    'f(print a, lambda)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 11),
    'f(print a, x := 1)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 13),
    '(print a, x := 1)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 2, 1, 12),
    '[print a, b, x := 1]': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 2, 1, 15),
    'f(print a, a.b := 1)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 15),
    '(print a, a.b := 1)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 2, 1, 14),
    'f(print a, a + 1, x := 1)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 20),
    'f(print a, lambda: 1, x := 1)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 24),
    '(print x := 1)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 2, 1, 9),
    'print +': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'f(print a +)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 10),
    'f(print a, b c)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 15),
    'f(print a, (b c))': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 13, 1, 16),
    'f(print a, b if c)': ('SyntaxError', "expected 'else' after 'if' expression", 1, 12, 1, 18),
    'f(print a, {1: })': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 14, 1, 15),
    'f(print a, print a)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 12, 1, 19),
    '(print a, x := 1': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 2, 1, 12),
    'f(print a, b +': ('SyntaxError', "'(' was never closed", 1, 2, 1, 0),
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
