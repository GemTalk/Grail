"""The error of a ``for`` whose target is not a target followed by ``in`` (#3692).

CPython's error pass reads what follows the ``for`` again as expressions, with
the error rules on.  An error with a message of its own that it meets there is
the one reported: ``for 's' + (b c): pass`` is the missing comma.  Otherwise it
names a target that cannot be assigned to, in the longest run that parses.  In a
comprehension, the variables not being followed by ``in`` comes before that.

Grail said plain "invalid syntax" where the target stopped, or named the target
before it had read the rest.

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
    # An error of its own in what follows the for.
    "for 's' + (b c): pass": "for 's' + (b c): pass",
    "for 's' * (b c) in z: pass": "for 's' * (b c) in z: pass",
    "for f's' + (b c): pass": "for f's' + (b c): pass",
    'for a + [b if c]: pass': 'for a + [b if c]: pass',
    "for 's' in (b c): pass": "for 's' in (b c): pass",
    "for 's' in [b if c]: pass": "for 's' in [b if c]: pass",
    'for 1, (b c): pass': 'for 1, (b c): pass',
    'for a, 1 + f(b c) in z: pass': 'for a, 1 + f(b c) in z: pass',
    'for (a + (b c)) in z: pass': 'for (a + (b c)) in z: pass',
    'for a if b: pass': 'for a if b: pass',
    "for 's' a 't': pass": "for 's' a 't': pass",
    'for await a, (b c): pass': 'for await a, (b c): pass',
    "async for 's' + (b c) in z: pass": "async for 's' + (b c) in z: pass",
    # The target, in the longest run that parses.
    "for 's' + a: pass": "for 's' + a: pass",
    "for 's' + a +: pass": "for 's' + a +: pass",
    'for 1 in z: pass': 'for 1 in z: pass',
    'for 1 in z +: pass': 'for 1 in z +: pass',
    'for a, 1 +, b in z: pass': 'for a, 1 +, b in z: pass',
    'for f() in z: pass': 'for f() in z: pass',
    'for a, *f() in z: pass': 'for a, *f() in z: pass',
    'for await a in z: pass': 'for await a in z: pass',
    'for a if b else c in z: pass': 'for a if b else c in z: pass',
    'for (a, 1) in z: pass': 'for (a, 1) in z: pass',
    'for lambda: a in z: pass': 'for lambda: a in z: pass',
    'for a and b in z: pass': 'for a and b in z: pass',
    # No target to name.
    'for a: pass': 'for a: pass',
    'for a + : pass': 'for a + : pass',
    'for a b: pass': 'for a b: pass',
    'for a < b: pass': 'for a < b: pass',
    'for (a < b) in z: pass': 'for (a < b) in z: pass',
    'for await a < b: pass': 'for await a < b: pass',
    'for (1 +) in z: pass': 'for (1 +) in z: pass',
    'for a not b: pass': 'for a not b: pass',
    'for : pass': 'for : pass',
    # In a comprehension.
    "[a for 's' + (b c) in b]": "[a for 's' + (b c) in b]",
    "[a for 's' + [b if c] in b]": "[a for 's' + [b if c] in b]",
    '(a for 1 + f(b c) in z)': '(a for 1 + f(b c) in z)',
    '{a for 1 in (b c)}': '{a for 1 in (b c)}',
    '{a: b for a, (b c) + 1 in z}': '{a: b for a, (b c) + 1 in z}',
    "f(a for 's' in (b c))": "f(a for 's' in (b c))",
    '[a for x in y for 1 + (b c) in z]': '[a for x in y for 1 + (b c) in z]',
    '[a for a + in z]': '[a for a + in z]',
    '[a for a b in z]': '[a for a b in z]',
    '[a for a, b c in z]': '[a for a, b c in z]',
    '[a for a + b, c]': '[a for a + b, c]',
    '[a for 1, *f(b c) in z]': '[a for 1, *f(b c) in z]',
    '[a for a(), *b c in z]': '[a for a(), *b c in z]',
    '[a for a, *b]': '[a for a, *b]',
    '[a for a not b in z]': '[a for a not b in z]',
    '[a for a and b in z]': '[a for a and b in z]',
    '[a for 1 in z]': '[a for 1 in z]',
    '[a for a, f() in z]': '[a for a, f() in z]',
    '[a for *1 in z]': '[a for *1 in z]',
    '[a for await a in z]': '[a for await a in z]',
    '[a for a if b else c in z]': '[a for a if b else c in z]',
    '[a for lambda: a in z]': '[a for lambda: a in z]',
    '[a for -a in z]': '[a for -a in z]',
    # Targets.
    'for a in z: pass': 'for a in z: pass',
    'for a, *b in z: pass': 'for a, *b in z: pass',
    'for (a, [b, c.d]), e[1], in z: pass': 'for (a, [b, c.d]), e[1], in z: pass',
    'for a[1 in b] in z: pass': 'for a[1 in b] in z: pass',
    '[a for a, (b, *c) in z]': '[a for a, (b, *c) in z]',
    '[a for a.b, c[d] in z for e, in f]': '[a for a.b, c[d] in z for e, in f]',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    "for 's' + (b c): pass": ('SyntaxError', 'cannot assign to literal', 1, 5, 1, 8),
    "for 's' * (b c) in z: pass": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 15),
    "for f's' + (b c): pass": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 13, 1, 16),
    'for a + [b if c]: pass': ('SyntaxError', "expected 'else' after 'if' expression", 1, 10, 1, 16),
    "for 's' in (b c): pass": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 13, 1, 16),
    "for 's' in [b if c]: pass": ('SyntaxError', "expected 'else' after 'if' expression", 1, 13, 1, 19),
    'for 1, (b c): pass': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12),
    'for a, 1 + f(b c) in z: pass': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 14, 1, 17),
    'for (a + (b c)) in z: pass': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14),
    'for a if b: pass': ('SyntaxError', 'invalid syntax', 1, 7, 1, 9),
    "for 's' a 't': pass": ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 1, 9, 1, 10),
    'for await a, (b c): pass': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 15, 1, 18),
    "async for 's' + (b c) in z: pass": ('SyntaxError', 'cannot assign to literal', 1, 11, 1, 14),
    "for 's' + a: pass": ('SyntaxError', 'cannot assign to expression', 1, 5, 1, 12),
    "for 's' + a +: pass": ('SyntaxError', 'cannot assign to expression', 1, 5, 1, 12),
    'for 1 in z: pass': ('SyntaxError', 'cannot assign to literal', 1, 5, 1, 6),
    'for 1 in z +: pass': ('SyntaxError', 'cannot assign to literal', 1, 5, 1, 6),
    'for a, 1 +, b in z: pass': ('SyntaxError', 'cannot assign to literal', 1, 8, 1, 9),
    'for f() in z: pass': ('SyntaxError', 'cannot assign to function call', 1, 5, 1, 8),
    'for a, *f() in z: pass': ('SyntaxError', 'cannot assign to function call', 1, 9, 1, 12),
    'for await a in z: pass': ('SyntaxError', 'cannot assign to await expression', 1, 5, 1, 12),
    'for a if b else c in z: pass': ('SyntaxError', 'cannot assign to conditional expression', 1, 5, 1, 23),
    'for (a, 1) in z: pass': ('SyntaxError', 'cannot assign to literal', 1, 9, 1, 10),
    'for lambda: a in z: pass': ('SyntaxError', 'cannot assign to lambda', 1, 5, 1, 19),
    'for a and b in z: pass': ('SyntaxError', 'cannot assign to expression', 1, 5, 1, 17),
    'for a: pass': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'for a + : pass': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'for a b: pass': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'for a < b: pass': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'for (a < b) in z: pass': ('SyntaxError', 'invalid syntax', 1, 13, 1, 15),
    'for await a < b: pass': ('SyntaxError', 'invalid syntax', 1, 5, 1, 10),
    'for (1 +) in z: pass': ('SyntaxError', 'invalid syntax', 1, 9, 1, 10),
    'for a not b: pass': ('SyntaxError', 'invalid syntax', 1, 7, 1, 10),
    'for : pass': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    "[a for 's' + (b c) in b]": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 15, 1, 18),
    "[a for 's' + [b if c] in b]": ('SyntaxError', "expected 'else' after 'if' expression", 1, 15, 1, 21),
    '(a for 1 + f(b c) in z)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 14, 1, 17),
    '{a for 1 in (b c)}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 14, 1, 17),
    '{a: b for a, (b c) + 1 in z}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 15, 1, 18),
    "f(a for 's' in (b c))": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 17, 1, 20),
    '[a for x in y for 1 + (b c) in z]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 24, 1, 27),
    '[a for a + in z]': ('SyntaxError', "'in' expected after for-loop variables", 1, 12, 1, 14),
    '[a for a b in z]': ('SyntaxError', "'in' expected after for-loop variables", 1, 10, 1, 11),
    '[a for a, b c in z]': ('SyntaxError', "'in' expected after for-loop variables", 1, 13, 1, 14),
    '[a for a + b, c]': ('SyntaxError', "'in' expected after for-loop variables", 1, 16, 1, 17),
    '[a for 1, *f(b c) in z]': ('SyntaxError', "'in' expected after for-loop variables", 1, 11, 1, 12),
    '[a for a(), *b c in z]': ('SyntaxError', "'in' expected after for-loop variables", 1, 13, 1, 14),
    '[a for a, *b]': ('SyntaxError', "'in' expected after for-loop variables", 1, 13, 1, 14),
    '[a for a not b in z]': ('SyntaxError', "'in' expected after for-loop variables", 1, 10, 1, 13),
    '[a for a and b in z]': ('SyntaxError', "'in' expected after for-loop variables", 1, 10, 1, 13),
    '[a for 1 in z]': ('SyntaxError', 'cannot assign to literal', 1, 8, 1, 9),
    '[a for a, f() in z]': ('SyntaxError', 'cannot assign to function call', 1, 11, 1, 14),
    '[a for *1 in z]': ('SyntaxError', 'cannot assign to literal', 1, 9, 1, 10),
    '[a for await a in z]': ('SyntaxError', 'cannot assign to await expression', 1, 8, 1, 15),
    '[a for a if b else c in z]': ('SyntaxError', "'in' expected after for-loop variables", 1, 10, 1, 12),
    '[a for lambda: a in z]': ('SyntaxError', 'cannot assign to lambda', 1, 8, 1, 22),
    '[a for -a in z]': ('SyntaxError', 'cannot assign to expression', 1, 8, 1, 10),
    'for a in z: pass': 'compiled',
    'for a, *b in z: pass': 'compiled',
    'for (a, [b, c.d]), e[1], in z: pass': 'compiled',
    'for a[1 in b] in z: pass': 'compiled',
    '[a for a, (b, *c) in z]': 'compiled',
    '[a for a.b, c[d] in z for e, in f]': 'compiled',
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
