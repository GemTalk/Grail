"""Where the missing-comma hint ends when a ``:=`` follows the second expression.

Inside brackets, two expressions side by side are "invalid syntax. Perhaps
you forgot a comma?", over the two.  CPython's rule is ``invalid_expression:
a=disjunction b=expression_without_invalid``, and an ``expression`` takes no
walrus: in ``[a b := 1]`` the hint ends at ``b``.  A bracket inside the second
expression still allows its own, so ``1 (b := 1)`` is taken whole.

Grail parsed the second expression with the walrus allowed as the bracket
around it allows one, so the hint ran on to the end of the walrus's value
(#3557).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def error_of(src):
    try:
        compile(src + '\n', '<test>', 'exec')
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)
    return 'compiled'


CASES = {
    'in a list': '[a b := 1]',
    'in parentheses': '(a b := 1)',
    'in a set': '{a b := 1}',
    'in a dict value': '{k: a b := 1}',
    'in a later list item': '[x, a b := 1]',
    'in a condition': 'if (a b := 1): pass',
    'in a comprehension': '[a b := 1 for x in y]',
    'in an f-string field': 'f"{(a b := 1)}"',
    'in a call inside a list': 'print([a b := 1])',
    'after a number': '[1 b := 1]',
    'after a call': '[f(x) b := 1]',
    'after a conditional': '[a if c else d b := 1]',
    'after a lambda': '[lambda: a b := 1]',
    'after a walrus': '[a := b b := 1]',
    'the value is two expressions': '[a b := c d]',
    # These already agreed.
    'in a subscript': 'a[a b := 1]',
    'the value stops partway': '[a b := 1 +]',
    'no value': '[a b :=]',
    'the target is an attribute': '[a b.c := 1]',
    'the target is a subscript': '[a b[0] := 1]',
    'the target is a number': '[a 1 := 1]',
    'the target is a sum': '[a b + c := 1]',
    'the target is a conditional': '[a b if c else d := 1]',
    'the target is a lambda': '[a lambda: b := 1]',
    'the target is a walrus in parentheses': '[a (b := 1) := 2]',
    'a walrus in parentheses is the second expression': '[a 1 (b := 1)]',
    'a set with a walrus is the second expression': '[a if c else d {b := 1}]',
    'in a call': 'f(a b := 1)',
    'in a keyword argument': 'f(k=a b := 1)',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    'in a list': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 5),
    'in parentheses': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 5),
    'in a set': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 5),
    'in a dict value': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 5, 1, 8),
    'in a later list item': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 5, 1, 8),
    'in a condition': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 5, 1, 8),
    'in a comprehension': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 5),
    'in an f-string field': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 5, 1, 8),
    'in a call inside a list': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11),
    'after a number': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 5),
    'after a call': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 8),
    'after a conditional': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 14, 1, 17),
    'after a lambda': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13),
    'after a walrus': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10),
    'the value is two expressions': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 5),
    'in a subscript': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'the value stops partway': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 5),
    'no value': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 5),
    'the target is an attribute': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 7),
    'the target is a subscript': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 8),
    'the target is a number': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 5),
    'the target is a sum': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 9),
    'the target is a conditional': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 17),
    'the target is a lambda': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 13),
    'the target is a walrus in parentheses': ('SyntaxError', 'cannot use assignment expressions with function call', 1, 2, 1, 12),
    'a walrus in parentheses is the second expression': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 14),
    'a set with a walrus is the second expression': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 14, 1, 24),
    'in a call': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'in a keyword argument': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 5, 1, 8),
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
