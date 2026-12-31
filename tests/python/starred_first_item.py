"""An error in the starred first item of a bracket (#3259).

A display takes only a bitwise_or after a ``*``, but CPython's error rules read
the first item in a bracket as a starred_expression, whose operand is a whole
expression.  So ``[*a if b]`` is the conditional with no ``else`` and ``[*a y]``
the missing comma, where Grail said plain "invalid syntax" after the operand.
What may follow the item has errors of its own: a comprehension's clauses, an
``=``, and the end of a group.

A later item is only a ``*`` and a bitwise_or to those rules as well, so
``[1, *a if b]`` stays plain invalid syntax.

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
    # An error in the operand.
    '[*a if b]': '[*a if b]',
    '(*a if b)': '(*a if b)',
    '{*a if b}': '{*a if b}',
    'x = [*a if b]': 'x = [*a if b]',
    '[*a if b else c if d]': '[*a if b else c if d]',
    '[*a if b else]': '[*a if b else]',
    '[*a y]': '[*a y]',
    '(*a y)': '(*a y)',
    '{*a y}': '{*a y}',
    '[*a y z]': '[*a y z]',
    '(*a y, z)': '(*a y, z)',
    '[*a\ny]': '[*a\ny]',
    '[*a + b y]': '[*a + b y]',
    '[*lambda: a y]': '[*lambda: a y]',
    '[*not a y]': '[*not a y]',
    '[*a < b y]': '[*a < b y]',
    '[*a and b if c]': '[*a and b if c]',
    'f([*a y])': 'f([*a y])',
    'del [*a y]': 'del [*a y]',
    'if (*a y): pass': 'if (*a y): pass',
    # Complete, but not a bitwise_or.
    '[*a if b else c]': '[*a if b else c]',
    '[*not a]': '[*not a]',
    '{*a or b}': '{*a or b}',
    '[*a if b else c, d]': '[*a if b else c, d]',
    # The end of a group.
    '(*a if b else c)': '(*a if b else c)',
    '(*a or b)': '(*a or b)',
    '(*a)': '(*a)',
    '(*a or b, c)': '(*a or b, c)',
    # An assignment to it.
    '[*a = b]': '[*a = b]',
    '(*a = b)': '(*a = b)',
    '{*a == b = c}': '{*a == b = c}',
    '[*a = ]': '[*a = ]',
    'z[*a = b]': 'z[*a = b]',
    'z[1, *a = b]': 'z[1, *a = b]',
    'f(*a = b)': 'f(*a = b)',
    'f(*a = )': 'f(*a = )',
    # A comprehension after it.
    '[*a for b in c]': '[*a for b in c]',
    '[*a if b else c for i in z]': '[*a if b else c for i in z]',
    '{*a < b for i in z}': '{*a < b for i in z}',
    '(*not a for i in z)': '(*not a for i in z)',
    '[*a for b]': '[*a for b]',
    '{*a for b c}': '{*a for b c}',
    '(*a for b, c)': '(*a for b, c)',
    '[*a for b in]': '[*a for b in]',
    '[*a for b in c d]': '[*a for b in c d]',
    '[*a for b in c if]': '[*a for b in c if]',
    '[*a for b in c for d in]': '[*a for b in c for d in]',
    '{*a for b in +}': '{*a for b in +}',
    'a {*b for c in d if}': 'a {*b for c in d if}',
    '[*a async for b]': '[*a async for b]',
    'z[*a for b]': 'z[*a for b]',
    'z[*a for b in c]': 'z[*a for b in c]',
    'f(*a for b)': 'f(*a for b)',
    # No operand at all.
    '[*]': '[*]',
    '[*+]': '[*+]',
    '[*if]': '[*if]',
    '[*pass]': '[*pass]',
    '(*break, 1)': '(*break, 1)',
    'f(*continue y)': 'f(*continue y)',
    'z[*pass]': 'z[*pass]',
    '[*(pass)]': '[*(pass)]',
    '[*a + pass]': '[*a + pass]',
    # A later item.
    '[1, *a if b]': '[1, *a if b]',
    '[1, *a y]': '[1, *a y]',
    '(1, *a or b)': '(1, *a or b)',
    '{1, *a = b}': '{1, *a = b}',
    # In an expression CPython has read already, with the rules off.
    "'s' [*a y]": "'s' [*a y]",
    "'s' [*a = b]": "'s' [*a = b]",
    'print b [*c = d]': 'print b [*c = d]',
    'print b [*c for d in e]': 'print b [*c for d in e]',
    'print b (*c = d)': 'print b (*c = d)',
    "print f's' [*c for d in e]": "print f's' [*c for d in e]",
    # A bracket never closed: where CPython reads to the end, it is the error.
    '[*a for b in (pass': '[*a for b in (pass',
    'z[*a for b in c': 'z[*a for b in c',
    '[*a y': '[*a y',
    'x = a b {*c for d in e': 'x = a b {*c for d in e',
    'a b (*c = d': 'a b (*c = d',
    'f(a b [*c for d in e': 'f(a b [*c for d in e',
    'print b [*c =': 'print b [*c =',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    '[*a if b]': ('SyntaxError', "expected 'else' after 'if' expression", 1, 3, 1, 9),
    '(*a if b)': ('SyntaxError', "expected 'else' after 'if' expression", 1, 3, 1, 9),
    '{*a if b}': ('SyntaxError', "expected 'else' after 'if' expression", 1, 3, 1, 9),
    'x = [*a if b]': ('SyntaxError', "expected 'else' after 'if' expression", 1, 7, 1, 13),
    '[*a if b else c if d]': ('SyntaxError', "expected 'else' after 'if' expression", 1, 15, 1, 21),
    '[*a if b else]': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 14, 1, 15),
    '[*a y]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    '(*a y)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    '{*a y}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    '[*a y z]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    '(*a y, z)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    '[*a\ny]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 2),
    '[*a + b y]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 10),
    '[*lambda: a y]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14),
    '[*not a y]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 10),
    '[*a < b y]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 10),
    '[*a and b if c]': ('SyntaxError', "expected 'else' after 'if' expression", 1, 3, 1, 15),
    'f([*a y])': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 5, 1, 8),
    'del [*a y]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10),
    'if (*a y): pass': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9),
    '[*a if b else c]': ('SyntaxError', 'invalid syntax', 1, 5, 1, 7),
    '[*not a]': ('SyntaxError', 'invalid syntax', 1, 3, 1, 6),
    '{*a or b}': ('SyntaxError', 'invalid syntax', 1, 5, 1, 7),
    '[*a if b else c, d]': ('SyntaxError', 'invalid syntax', 1, 5, 1, 7),
    '(*a if b else c)': ('SyntaxError', 'cannot use starred expression here', 1, 2, 1, 16),
    '(*a or b)': ('SyntaxError', 'cannot use starred expression here', 1, 2, 1, 9),
    '(*a)': ('SyntaxError', 'cannot use starred expression here', 1, 2, 1, 4),
    '(*a or b, c)': ('SyntaxError', 'invalid syntax', 1, 5, 1, 7),
    '[*a = b]': ('SyntaxError', 'cannot assign to iterable argument unpacking', 1, 2, 1, 8),
    '(*a = b)': ('SyntaxError', 'cannot assign to iterable argument unpacking', 1, 2, 1, 8),
    '{*a == b = c}': ('SyntaxError', 'cannot assign to iterable argument unpacking', 1, 2, 1, 13),
    '[*a = ]': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'z[*a = b]': ('SyntaxError', 'cannot assign to iterable argument unpacking', 1, 3, 1, 9),
    'z[1, *a = b]': ('SyntaxError', 'cannot assign to iterable argument unpacking', 1, 6, 1, 12),
    'f(*a = b)': ('SyntaxError', 'cannot assign to iterable argument unpacking', 1, 3, 1, 9),
    'f(*a = )': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    '[*a for b in c]': ('SyntaxError', 'iterable unpacking cannot be used in comprehension', 1, 2, 1, 4),
    '[*a if b else c for i in z]': ('SyntaxError', 'iterable unpacking cannot be used in comprehension', 1, 2, 1, 16),
    '{*a < b for i in z}': ('SyntaxError', 'iterable unpacking cannot be used in comprehension', 1, 2, 1, 8),
    '(*not a for i in z)': ('SyntaxError', 'iterable unpacking cannot be used in comprehension', 1, 2, 1, 8),
    '[*a for b]': ('SyntaxError', "'in' expected after for-loop variables", 1, 10, 1, 11),
    '{*a for b c}': ('SyntaxError', "'in' expected after for-loop variables", 1, 11, 1, 12),
    '(*a for b, c)': ('SyntaxError', "'in' expected after for-loop variables", 1, 13, 1, 14),
    '[*a for b in]': ('SyntaxError', 'invalid syntax', 1, 5, 1, 8),
    '[*a for b in c d]': ('SyntaxError', 'iterable unpacking cannot be used in comprehension', 1, 2, 1, 4),
    '[*a for b in c if]': ('SyntaxError', 'iterable unpacking cannot be used in comprehension', 1, 2, 1, 4),
    '[*a for b in c for d in]': ('SyntaxError', 'iterable unpacking cannot be used in comprehension', 1, 2, 1, 4),
    '{*a for b in +}': ('SyntaxError', 'invalid syntax', 1, 5, 1, 8),
    'a {*b for c in d if}': ('SyntaxError', 'iterable unpacking cannot be used in comprehension', 1, 4, 1, 6),
    '[*a async for b]': ('SyntaxError', "'in' expected after for-loop variables", 1, 16, 1, 17),
    'z[*a for b]': ('SyntaxError', "'in' expected after for-loop variables", 1, 11, 1, 12),
    'z[*a for b in c]': ('SyntaxError', 'iterable unpacking cannot be used in comprehension', 1, 3, 1, 5),
    'f(*a for b)': ('SyntaxError', "'in' expected after for-loop variables", 1, 11, 1, 12),
    '[*]': ('SyntaxError', 'Invalid star expression', 1, 3, 1, 4),
    '[*+]': ('SyntaxError', 'Invalid star expression', 1, 4, 1, 5),
    '[*if]': ('SyntaxError', 'Invalid star expression', 1, 3, 1, 5),
    '[*pass]': ('SyntaxError', 'Invalid star expression', 1, 7, 1, 8),
    '(*break, 1)': ('SyntaxError', 'Invalid star expression', 1, 8, 1, 9),
    'f(*continue y)': ('SyntaxError', 'Invalid star expression', 1, 13, 1, 14),
    'z[*pass]': ('SyntaxError', 'Invalid star expression', 1, 8, 1, 9),
    '[*(pass)]': ('SyntaxError', 'Invalid star expression', 1, 8, 1, 9),
    '[*a + pass]': ('SyntaxError', 'invalid syntax', 1, 7, 1, 11),
    '[1, *a if b]': ('SyntaxError', 'invalid syntax', 1, 8, 1, 10),
    '[1, *a y]': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    '(1, *a or b)': ('SyntaxError', 'invalid syntax', 1, 8, 1, 10),
    '{1, *a = b}': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    "'s' [*a y]": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10),
    "'s' [*a = b]": ('SyntaxError', 'cannot assign to iterable argument unpacking', 1, 6, 1, 12),
    'print b [*c = d]': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 8),
    'print b [*c for d in e]': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 8),
    'print b (*c = d)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 8),
    "print f's' [*c for d in e]": ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 11),
    '[*a for b in (pass': ('SyntaxError', "'(' was never closed", 1, 14, 1, 0),
    'z[*a for b in c': ('SyntaxError', "'[' was never closed", 1, 2, 1, 0),
    '[*a y': ('SyntaxError', "'[' was never closed", 1, 1, 1, 0),
    'x = a b {*c for d in e': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a b (*c = d': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    'f(a b [*c for d in e': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'print b [*c =': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 8),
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
