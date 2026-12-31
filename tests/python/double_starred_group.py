"""A parenthesis that opens with ** (#3514).

CPython's invalid_group is ``'(' a='**' expression ')'``.  So only a whole
``(**expression)`` is "cannot use double starred expression here", and an error
in the expression is the one raised.  Anything else is plain invalid syntax at
the ``**``, where Grail gave the message for every group that opens with one.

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
    # The whole group.
    '(**b)': '(**b)',
    'x = (**b)': 'x = (**b)',
    'f((**b))': 'f((**b))',
    '[(**b), c]': '[(**b), c]',
    '(**b) = 1': '(**b) = 1',
    'del (**b)': 'del (**b)',
    '(**b or c)': '(**b or c)',
    '(**b if c else d)': '(**b if c else d)',
    '(**lambda: b)': '(**lambda: b)',
    # Not the whole group.
    '(**b, c)': '(**b, c)',
    '(**b,)': '(**b,)',
    '(**b +)': '(**b +)',
    '(**b for x in y)': '(**b for x in y)',
    '(**)': '(**)',
    '(***b)': '(***b)',
    '(**b := c)': '(**b := c)',
    '(**b = c)': '(**b = c)',
    '(**b: c)': '(**b: c)',
    '(**yield b)': '(**yield b)',
    '(**pass)': '(**pass)',
    # An error in the expression.
    '(**b c)': '(**b c)',
    '(**(b c))': '(**(b c))',
    '(**b if c)': '(**b if c)',
    '(**{1: })': '(**{1: })',
    '(**print b)': '(**print b)',
    '(**[b for c])': '(**[b for c])',
    '(**pass if b else c)': '(**pass if b else c)',
    # Read already, with the rules off.
    'a b (**b)': 'a b (**b)',
    "'s' [(**b)]": "'s' [(**b)]",
    # A bracket never closed.
    '(**b': '(**b',
    '(**b c': '(**b c',
    '(**b, c': '(**b, c',
    '(**b +': '(**b +',
    '(**b for x in y': '(**b for x in y',
    # A call takes one.
    'a (**b)': 'a (**b)',
    'a (**b, **c)': 'a (**b, **c)',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    '(**b)': ('SyntaxError', 'cannot use double starred expression here', 1, 2, 1, 4),
    'x = (**b)': ('SyntaxError', 'cannot use double starred expression here', 1, 6, 1, 8),
    'f((**b))': ('SyntaxError', 'cannot use double starred expression here', 1, 4, 1, 6),
    '[(**b), c]': ('SyntaxError', 'cannot use double starred expression here', 1, 3, 1, 5),
    '(**b) = 1': ('SyntaxError', 'cannot use double starred expression here', 1, 2, 1, 4),
    'del (**b)': ('SyntaxError', 'cannot use double starred expression here', 1, 6, 1, 8),
    '(**b or c)': ('SyntaxError', 'cannot use double starred expression here', 1, 2, 1, 4),
    '(**b if c else d)': ('SyntaxError', 'cannot use double starred expression here', 1, 2, 1, 4),
    '(**lambda: b)': ('SyntaxError', 'cannot use double starred expression here', 1, 2, 1, 4),
    '(**b, c)': ('SyntaxError', 'invalid syntax', 1, 2, 1, 4),
    '(**b,)': ('SyntaxError', 'invalid syntax', 1, 2, 1, 4),
    '(**b +)': ('SyntaxError', 'invalid syntax', 1, 2, 1, 4),
    '(**b for x in y)': ('SyntaxError', 'invalid syntax', 1, 2, 1, 4),
    '(**)': ('SyntaxError', 'invalid syntax', 1, 2, 1, 4),
    '(***b)': ('SyntaxError', 'invalid syntax', 1, 2, 1, 4),
    '(**b := c)': ('SyntaxError', 'invalid syntax', 1, 2, 1, 4),
    '(**b = c)': ('SyntaxError', 'invalid syntax', 1, 2, 1, 4),
    '(**b: c)': ('SyntaxError', 'invalid syntax', 1, 2, 1, 4),
    '(**yield b)': ('SyntaxError', 'invalid syntax', 1, 2, 1, 4),
    '(**pass)': ('SyntaxError', 'invalid syntax', 1, 2, 1, 4),
    '(**b c)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 7),
    '(**(b c))': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 5, 1, 8),
    '(**b if c)': ('SyntaxError', "expected 'else' after 'if' expression", 1, 4, 1, 10),
    '(**{1: })': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 6, 1, 7),
    '(**print b)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 4, 1, 11),
    '(**[b for c])': ('SyntaxError', "'in' expected after for-loop variables", 1, 12, 1, 13),
    '(**pass if b else c)': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 4, 1, 8),
    'a b (**b)': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    "'s' [(**b)]": ('SyntaxError', 'cannot use double starred expression here', 1, 7, 1, 9),
    '(**b': ('SyntaxError', "'(' was never closed", 1, 1, 1, 0),
    '(**b c': ('SyntaxError', "'(' was never closed", 1, 1, 1, 0),
    '(**b, c': ('SyntaxError', 'invalid syntax', 1, 2, 1, 4),
    '(**b +': ('SyntaxError', "'(' was never closed", 1, 1, 1, 0),
    '(**b for x in y': ('SyntaxError', 'invalid syntax', 1, 2, 1, 4),
    'a (**b)': 'compiled',
    'a (**b, **c)': 'compiled',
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
