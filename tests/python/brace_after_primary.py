"""An error in the braces right after an expression (#3726).

After every primary, CPython tries a call with a generator expression.  With the
error rules on, invalid_comprehension takes a ``{`` to open one, and reads the
first items in the braces.  So ``a {b c}`` is the missing comma between ``b``
and ``c``, where Grail said plain "invalid syntax" at the brace.

Braces with no error in the items it reads stay plain invalid syntax, and so do
those after a primary that CPython has read already with the rules off.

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
    # An error in an item.
    'a {b c}': 'a {b c}',
    'x = a {b c}': 'x = a {b c}',
    'f(a {b c})': 'f(a {b c})',
    '1 {*b c}': '1 {*b c}',
    'a {b, c d}': 'a {b, c d}',
    'a {b, c d, e}': 'a {b, c d, e}',
    'a {b if c}': 'a {b if c}',
    'a {b := c d}': 'a {b := c d}',
    'a {(b c)}': 'a {(b c)}',
    'a {b c: d}': 'a {b c: d}',
    'a {[b if c]: d}': 'a {[b if c]: d}',
    'a {b = c}': 'a {b = c}',
    'a {1 = c}': 'a {1 = c}',
    'a {x.y := 1}': 'a {x.y := 1}',
    'a {print b}': 'a {print b}',
    "a {'s' b 't'}": "a {'s' b 't'}",
    'a {*(b c)}': 'a {*(b c)}',
    'a {a {b c}}': 'a {a {b c}}',
    'a {f(b c)}': 'a {f(b c)}',
    # A comprehension it is the wrong shape for.
    'a {*b for c in d}': 'a {*b for c in d}',
    'a {b, c for d in e}': 'a {b, c for d in e}',
    'a {b, for c in d}': 'a {b, for c in d}',
    'a {*b for c d}': 'a {*b for c d}',
    # After any primary, wherever it is.
    'a.b {b c}': 'a.b {b c}',
    'a() {b c}': 'a() {b c}',
    'a[1] {b c}': 'a[1] {b c}',
    '(a) {b c}': '(a) {b c}',
    '{a} {b c}': '{a} {b c}',
    'None {b c}': 'None {b c}',
    '-a {b c}': '-a {b c}',
    'a + b {b c}': 'a + b {b c}',
    'not a {b c}': 'not a {b c}',
    'await a {b c}': 'await a {b c}',
    'a if b else c {b c}': 'a if b else c {b c}',
    'lambda: a {b c}': 'lambda: a {b c}',
    '[a {b c}]': '[a {b c}]',
    '{1: a {b c}}': '{1: a {b c}}',
    'z[a {b c}]': 'z[a {b c}]',
    'return a {b c}': 'return a {b c}',
    'if a {b c}: pass': 'if a {b c}: pass',
    'for i in a {b c}: pass': 'for i in a {b c}: pass',
    'for 1 {b c}: pass': 'for 1 {b c}: pass',
    'for a {b c} in z: pass': 'for a {b c} in z: pass',
    '[i for i in a {b c}]': '[i for i in a {b c}]',
    '[i for i in z if a {b c}]': '[i for i in z if a {b c}]',
    'with a {b c}: pass': 'with a {b c}: pass',
    'del a {b c}': 'del a {b c}',
    'del 1 {b c}': 'del 1 {b c}',
    'f"{a {b c}}"': 'f"{a {b c}}"',
    # Where the variables of a comprehension stop.
    '[i for a {b} in z]': '[i for a {b} in z]',
    '[i for a {b, c} in z]': '[i for a {b, c} in z]',
    '[i for a {} in z]': '[i for a {} in z]',
    '[i for a {b: c} in z]': '[i for a {b: c} in z]',
    '[i for a {b if c} in z]': '[i for a {b if c} in z]',
    '[i for a {b c} in z]': '[i for a {b c} in z]',
    # No error in the items it reads.
    'a {b}': 'a {b}',
    'a {}': 'a {}',
    'a {b: c}': 'a {b: c}',
    'a {b: c d}': 'a {b: c d}',
    'a {**b c}': 'a {**b c}',
    'a {b for c d}': 'a {b for c d}',
    'a {b +}': 'a {b +}',
    'f(a {b})': 'f(a {b})',
    # Read already, with the rules off.
    "'s' {b c}": "'s' {b c}",
    "'s' {(b c)}": "'s' {(b c)}",
    "'s' {b if c}": "'s' {b if c}",
    "'s' -a {b, for c}": "'s' -a {b, for c}",
    'foo a {b} {c d}': 'foo a {b} {c d}',
    # Not a primary before it.
    'a + {b c}': 'a + {b c}',
    'x = {b c}': 'x = {b c}',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    'a {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 7),
    'x = a {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11),
    'f(a {b c})': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9),
    '1 {*b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 5, 1, 8),
    'a {b, c d}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10),
    'a {b, c d, e}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10),
    'a {b if c}': ('SyntaxError', "expected 'else' after 'if' expression", 1, 4, 1, 10),
    'a {b := c d}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12),
    'a {(b c)}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 5, 1, 8),
    'a {b c: d}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 7),
    'a {[b if c]: d}': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 1, 11),
    'a {b = c}': ('SyntaxError', "invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 4, 1, 9),
    'a {1 = c}': ('SyntaxError', "cannot assign to literal here. Maybe you meant '==' instead of '='?", 1, 4, 1, 5),
    'a {x.y := 1}': ('SyntaxError', 'cannot use assignment expressions with attribute', 1, 4, 1, 7),
    'a {print b}': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 4, 1, 11),
    "a {'s' b 't'}": ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 1, 8, 1, 9),
    'a {*(b c)}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9),
    'a {a {b c}}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10),
    'a {f(b c)}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9),
    'a {*b for c in d}': ('SyntaxError', 'iterable unpacking cannot be used in comprehension', 1, 4, 1, 6),
    'a {b, c for d in e}': ('SyntaxError', 'did you forget parentheses around the comprehension target?', 1, 4, 1, 8),
    'a {b, for c in d}': ('SyntaxError', 'did you forget parentheses around the comprehension target?', 1, 4, 1, 6),
    'a {*b for c d}': ('SyntaxError', "'in' expected after for-loop variables", 1, 13, 1, 14),
    'a.b {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9),
    'a() {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9),
    'a[1] {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10),
    '(a) {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9),
    '{a} {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9),
    'None {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10),
    '-a {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 5, 1, 8),
    'a + b {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11),
    'not a {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11),
    'await a {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13),
    'a if b else c {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 16, 1, 19),
    'lambda: a {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 15),
    '[a {b c}]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 5, 1, 8),
    '{1: a {b c}}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11),
    'z[a {b c}]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9),
    'return a {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14),
    'if a {b c}: pass': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10),
    'for i in a {b c}: pass': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 13, 1, 16),
    'for 1 {b c}: pass': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11),
    'for a {b c} in z: pass': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11),
    '[i for i in a {b c}]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 16, 1, 19),
    '[i for i in z if a {b c}]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 21, 1, 24),
    'with a {b c}: pass': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12),
    'del a {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11),
    'del 1 {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11),
    'f"{a {b c}}"': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10),
    '[i for a {b} in z]': ('SyntaxError', "'in' expected after for-loop variables", 1, 12, 1, 13),
    '[i for a {b, c} in z]': ('SyntaxError', "'in' expected after for-loop variables", 1, 15, 1, 16),
    '[i for a {} in z]': ('SyntaxError', "'in' expected after for-loop variables", 1, 11, 1, 12),
    '[i for a {b: c} in z]': ('SyntaxError', "'in' expected after for-loop variables", 1, 12, 1, 13),
    '[i for a {b if c} in z]': ('SyntaxError', "expected 'else' after 'if' expression", 1, 11, 1, 17),
    '[i for a {b c} in z]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14),
    'a {b}': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    'a {}': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    'a {b: c}': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    'a {b: c d}': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    'a {**b c}': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    'a {b for c d}': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    'a {b +}': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    'f(a {b})': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 8),
    "'s' {b c}": ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    "'s' {(b c)}": ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    "'s' {b if c}": ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    "'s' -a {b, for c}": ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'foo a {b} {c d}': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'a + {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9),
    'x = {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9),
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
