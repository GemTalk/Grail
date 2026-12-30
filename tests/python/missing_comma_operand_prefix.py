"""The missing-comma hint when the second expression is followed by more.

Inside brackets, two expressions side by side are "invalid syntax. Perhaps
you forgot a comma?", over the two.  CPython's rule is ``invalid_expression:
a=disjunction b=expression_without_invalid``, and its ``b`` is a PEG parse:
it backs off from ``b +``, ``b.`` or ``c (`` to the longest prefix that is an
expression, so a second expression with an operator, a dot, an ``if`` or an
unclosed call after it still gets the hint, which runs from ``a`` to ``b``.

Grail gave the hint only when the whole of what followed ``a`` parsed as an
expression, so ``f(a b +)`` was plain "invalid syntax" at ``b`` (#3217).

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
    # The issue's rows.
    'an operator after it': 'f(a b +)',
    'a minus after it': 'f(a b -)',
    'a star after it, in a list': '[a b *]',
    'a dot after it': 'f(a b.)',
    'an if after it': 'f(a b if)',
    'an unclosed call after it': 'f(a.b c (:\n  pass\n',
    'an unclosed call after it, in a list': 'x = [a.b c (:\n  pass\n',
    'an unclosed call after it, in a pattern': 'match x:\n case [y as z.w w (:\n  pass\n',
    # Other followers.
    'an if and a test after it': 'f(a b if c)',
    'an if, a test and an else after it': 'f(a b if c else)',
    'two dots after it': 'f(a b..)',
    'an ellipsis after it': 'f(a b...)',
    'a not after it': 'f(a b not)',
    'an in after it': 'f(a b in)',
    'an is after it': 'f(a b is)',
    'a power after it': 'f(a b **)',
    'a matrix product after it': 'f(a b @)',
    'an equals after it': 'f(a b = 1)',
    'a walrus after it': 'f(a b := 1)',
    'an augmented assignment after it': 'f(a b +=)',
    'an arrow after it': 'f(a b ->)',
    'a lambda after it': 'f(a b lambda)',
    'an await after it': 'f(a b await)',
    'a yield after it': 'f(a b yield)',
    'a for after it': 'f(a b for)',
    'an attribute then an operator': 'f(a b.c +)',
    'a call then an operator': 'f(a b(1) +)',
    'a number then an operator': 'f(a 1 +)',
    # Other first expressions.
    'after a number': 'f(1 b +)',
    'after an attribute': 'f(a.b b +)',
    'after a call': 'f(f(x) b.)',
    'after a subscript': 'f(a[0] b -)',
    'after a parenthesized name': 'f((a) b *)',
    'after a negation': 'f(-a b if)',
    'after a sum': 'f(a + 1 b +)',
    'after a not': 'f(not a b +)',
    'after a conditional': 'f(a if c else d b +)',
    'after a lambda': 'f(lambda: a b +)',
    # Other brackets.
    'in parentheses': '(a b +)',
    'in a set': '{a b +}',
    'in a subscript': 'a[a b +]',
    'in an assigned tuple': 'x = (a b.)',
    'in a keyword argument': 'f(k=a b +)',
    'in a later argument': 'f(x, a b +)',
    'in a dict value': '{k: a b +}',
    'after a star': 'f(*a b +)',
    # These already agreed.
    'a name after it': 'f(a b c)',
    'a string after a name': 'f(a "s" +)',
    'a string after a conditional': 'f(a if c else d "s" +)',
    'an unclosed call that never closes': 'f(a b()',
    'a bracket closed by a parenthesis': 'f(a b[)',
    'dots and an equals after an ellipsis': 'f(b.....=1)',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    'an operator after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'a minus after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'a star after it, in a list': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 5),
    'a dot after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'an if after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'an unclosed call after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 8),
    'an unclosed call after it, in a list': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 11),
    'an unclosed call after it, in a pattern': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 2, 13, 2, 18),
    'an if and a test after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'an if, a test and an else after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'two dots after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'an ellipsis after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'a not after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'an in after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'an is after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'a power after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'a matrix product after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'an equals after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'a walrus after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'an augmented assignment after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'an arrow after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'a lambda after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'an await after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'a yield after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'a for after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'an attribute then an operator': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 8),
    'a call then an operator': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 9),
    'a number then an operator': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'after a number': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'after an attribute': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 8),
    'after a call': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 9),
    'after a subscript': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 9),
    'after a parenthesized name': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 8),
    'after a negation': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 7),
    'after a sum': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 10),
    'after a not': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 10),
    'after a conditional': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 15, 1, 18),
    'after a lambda': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14),
    'in parentheses': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 5),
    'in a set': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 5),
    'in a subscript': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'in an assigned tuple': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9),
    'in a keyword argument': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 5, 1, 8),
    'in a later argument': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9),
    'in a dict value': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 5, 1, 8),
    'after a star': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 7),
    'a name after it': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'a string after a name': ('SyntaxError', 'invalid syntax', 1, 5, 1, 8),
    'a string after a conditional': ('SyntaxError', 'invalid syntax', 1, 17, 1, 20),
    'an unclosed call that never closes': ('SyntaxError', "'(' was never closed", 1, 2, 1, 0),
    'a bracket closed by a parenthesis': ('SyntaxError', "closing parenthesis ')' does not match opening parenthesis '['", 1, 7, 1, 7),
    'dots and an equals after an ellipsis': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 7),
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
