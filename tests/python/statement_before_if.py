"""A pass, break or continue where an expression was due, then "if" (#3735).

CPython's invalid_expression has ``pass if a else c`` as "expected expression
before 'if', but statement is given".  It parses the condition and the simple
statement ``c`` with the error rules on.  So an error in either is the one
raised, and with no statement there the error is plain invalid syntax.  Grail
gave the message for any ``else`` on the line.

That statement can read on to the end of the input, and then a bracket never
closed is the error (#3395).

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
    # The message, for any statement after the else.
    'pass if a else b': 'pass if a else b',
    'break if a else b = c': 'break if a else b = c',
    'continue if a else return': 'continue if a else return',
    'x = pass if a else b': 'x = pass if a else b',
    '(pass if a else b)': '(pass if a else b)',
    '[break if a else import b]': '[break if a else import b]',
    'pass if a else b c': 'pass if a else b c',
    'pass if a else b = c d': 'pass if a else b = c d',
    'pass if a else b +': 'pass if a else b +',
    'pass if a else pass': 'pass if a else pass',
    'pass if a else pass if b': 'pass if a else pass if b',
    'x = pass if a else yield': 'x = pass if a else yield',
    'f(k=pass if a else raise b from c)': 'f(k=pass if a else raise b from c)',
    'if pass if a else b: pass': 'if pass if a else b: pass',
    'pass if (a if b else c) else d': 'pass if (a if b else c) else d',
    'a if b else pass if c else d': 'a if b else pass if c else d',
    '(a if b else pass if c else d)': '(a if b else pass if c else d)',
    'a if b else pass if c': 'a if b else pass if c',
    # An error of its own in that statement.
    'pass if a else f(b c)': 'pass if a else f(b c)',
    'pass if a else (b if c)': 'pass if a else (b if c)',
    'pass if a else b if c': 'pass if a else b if c',
    'pass if a else b if c else': 'pass if a else b if c else',
    'pass if a else {1: }': 'pass if a else {1: }',
    'pass if a else print 1': 'pass if a else print 1',
    'pass if a else b = (c d)': 'pass if a else b = (c d)',
    'pass if a else return (b c)': 'pass if a else return (b c)',
    'pass if a else del 1': 'pass if a else del 1',
    'pass if a else 1 = b': 'pass if a else 1 = b',
    'pass if a else pass if b else c': 'pass if a else pass if b else c',
    'pass if a else pass if b else (c d)': 'pass if a else pass if b else (c d)',
    '(pass if a else b c)': '(pass if a else b c)',
    '(pass if a else return b c)': '(pass if a else return b c)',
    # Or in the condition.
    'pass if (a b) else c': 'pass if (a b) else c',
    'pass if {1: } else c': 'pass if {1: } else c',
    # No statement there, or no else.
    'pass if a else +': 'pass if a else +',
    'pass if a else': 'pass if a else',
    'pass if a else def b(): pass': 'pass if a else def b(): pass',
    'pass if a else global': 'pass if a else global',
    '(pass if a else *)': '(pass if a else *)',
    'pass if a': 'pass if a',
    'pass if a b else c': 'pass if a b else c',
    'pass if + else b': 'pass if + else b',
    'pass if a if b else c': 'pass if a if b else c',
    'pass if a, b else c': 'pass if a, b else c',
    # A del is one only before the end of the line.
    'pass if a else del b': 'pass if a else del b',
    '(pass if a else del b)': '(pass if a else del b)',
    # An operand, where no expression starts.
    'a + pass if b else c': 'a + pass if b else c',
    'not pass if b else c': 'not pass if b else c',
    '(a = pass if b else c)': '(a = pass if b else c)',
    # After a star.
    '[*pass if a else b]': '[*pass if a else b]',
    '[*pass if a]': '[*pass if a]',
    '[*pass if a else ]': '[*pass if a else ]',
    '[*pass if a if b else c]': '[*pass if a if b else c]',
    # Read already, with the rules off.
    "'s' pass if a else b": "'s' pass if a else b",
    "'s' [pass if a else b]": "'s' [pass if a else b]",
    'print a if b else pass': 'print a if b else pass',
    "f'{print a if b else pass'": "f'{print a if b else pass'",
    # A bracket never closed.
    'pass if a else (': 'pass if a else (',
    'x = (pass if a else b': 'x = (pass if a else b',
    'x = (pass if a else b)': 'x = (pass if a else b)',
    'x = (pass if a else b = (': 'x = (pass if a else b = (',
    'x = (pass if a else b:': 'x = (pass if a else b:',
    'x = (pass if a else b c': 'x = (pass if a else b c',
    '(pass if a else from b import (c)': '(pass if a else from b import (c)',
    'x = (pass if a if b': 'x = (pass if a if b',
    '(pass if a else +': '(pass if a else +',
    '(b = pass': '(b = pass',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    'pass if a else b': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 1, 1, 5),
    'break if a else b = c': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 1, 1, 6),
    'continue if a else return': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 1, 1, 9),
    'x = pass if a else b': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 5, 1, 9),
    '(pass if a else b)': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 2, 1, 6),
    '[break if a else import b]': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 2, 1, 7),
    'pass if a else b c': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 1, 1, 5),
    'pass if a else b = c d': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 1, 1, 5),
    'pass if a else b +': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 1, 1, 5),
    'pass if a else pass': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 1, 1, 5),
    'pass if a else pass if b': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 1, 1, 5),
    'x = pass if a else yield': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 5, 1, 9),
    'f(k=pass if a else raise b from c)': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 5, 1, 9),
    'if pass if a else b: pass': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 4, 1, 8),
    'pass if (a if b else c) else d': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 1, 1, 5),
    'a if b else pass if c else d': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 13, 1, 17),
    '(a if b else pass if c else d)': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 14, 1, 18),
    'a if b else pass if c': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 17),
    'pass if a else f(b c)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 18, 1, 21),
    'pass if a else (b if c)': ('SyntaxError', "expected 'else' after 'if' expression", 1, 17, 1, 23),
    'pass if a else b if c': ('SyntaxError', "expected 'else' after 'if' expression", 1, 16, 1, 22),
    'pass if a else b if c else': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 27, 1, 28),
    'pass if a else {1: }': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 18, 1, 19),
    'pass if a else print 1': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 16, 1, 23),
    'pass if a else b = (c d)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 21, 1, 24),
    'pass if a else return (b c)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 24, 1, 27),
    'pass if a else del 1': ('SyntaxError', 'cannot delete literal', 1, 20, 1, 21),
    'pass if a else 1 = b': ('SyntaxError', "cannot assign to literal here. Maybe you meant '==' instead of '='?", 1, 16, 1, 17),
    'pass if a else pass if b else c': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 16, 1, 20),
    'pass if a else pass if b else (c d)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 32, 1, 35),
    '(pass if a else b c)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 17, 1, 20),
    '(pass if a else return b c)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 24, 1, 27),
    'pass if (a b) else c': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13),
    'pass if {1: } else c': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 11, 1, 12),
    'pass if a else +': ('SyntaxError', 'invalid syntax', 1, 6, 1, 8),
    'pass if a else': ('SyntaxError', 'invalid syntax', 1, 6, 1, 8),
    'pass if a else def b(): pass': ('SyntaxError', 'invalid syntax', 1, 6, 1, 8),
    'pass if a else global': ('SyntaxError', 'invalid syntax', 1, 6, 1, 8),
    '(pass if a else *)': ('SyntaxError', 'invalid syntax', 1, 2, 1, 6),
    'pass if a': ('SyntaxError', 'invalid syntax', 1, 6, 1, 8),
    'pass if a b else c': ('SyntaxError', 'invalid syntax', 1, 6, 1, 8),
    'pass if + else b': ('SyntaxError', 'invalid syntax', 1, 6, 1, 8),
    'pass if a if b else c': ('SyntaxError', 'invalid syntax', 1, 6, 1, 8),
    'pass if a, b else c': ('SyntaxError', 'invalid syntax', 1, 6, 1, 8),
    'pass if a else del b': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 1, 1, 5),
    '(pass if a else del b)': ('SyntaxError', 'invalid syntax', 1, 2, 1, 6),
    'a + pass if b else c': ('SyntaxError', 'invalid syntax', 1, 5, 1, 9),
    'not pass if b else c': ('SyntaxError', 'invalid syntax', 1, 5, 1, 9),
    '(a = pass if b else c)': ('SyntaxError', 'invalid syntax', 1, 4, 1, 5),
    '[*pass if a else b]': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 3, 1, 7),
    '[*pass if a]': ('SyntaxError', 'Invalid star expression', 1, 12, 1, 13),
    '[*pass if a else ]': ('SyntaxError', 'Invalid star expression', 1, 18, 1, 19),
    '[*pass if a if b else c]': ('SyntaxError', 'Invalid star expression', 1, 13, 1, 15),
    "'s' pass if a else b": ('SyntaxError', 'invalid syntax', 1, 5, 1, 9),
    "'s' [pass if a else b]": ('SyntaxError', "expected expression before 'if', but statement is given", 1, 6, 1, 10),
    'print a if b else pass': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 19, 1, 23),
    "f'{print a if b else pass'": ('SyntaxError', "expected expression after 'else', but statement is given", 1, 22, 1, 26),
    'pass if a else (': ('SyntaxError', "'(' was never closed", 1, 16, 1, 0),
    'x = (pass if a else b': ('SyntaxError', "'(' was never closed", 1, 5, 1, 0),
    'x = (pass if a else b)': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 6, 1, 10),
    'x = (pass if a else b = (': ('SyntaxError', "'(' was never closed", 1, 25, 1, 0),
    'x = (pass if a else b:': ('SyntaxError', "'(' was never closed", 1, 5, 1, 0),
    'x = (pass if a else b c': ('SyntaxError', "'(' was never closed", 1, 5, 1, 0),
    '(pass if a else from b import (c)': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 2, 1, 6),
    'x = (pass if a if b': ('SyntaxError', 'invalid syntax', 1, 6, 1, 10),
    '(pass if a else +': ('SyntaxError', "'(' was never closed", 1, 1, 1, 0),
    '(b = pass': ('SyntaxError', 'invalid syntax', 1, 4, 1, 5),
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
