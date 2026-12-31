"""The error of a conditional whose ``else`` no expression follows (#3724).

CPython's rule is that no expression parses after the ``else``, so ``1 if a else
(1 +)`` is "expected expression after 'else', but statement is given", at the
parenthesis.  Grail asked only whether the token there could start one, and said
plain "invalid syntax" where the parse of it stopped.

An expression that parses in part is one: ``1 if a else b +`` is plain invalid
syntax.  And an error with a message of its own inside it is the one reported.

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
    # No expression there.
    '1 if a else +': '1 if a else +',
    '1 if a else - -': '1 if a else - -',
    '1 if a else (1 +)': '1 if a else (1 +)',
    '1 if a else [1 +]': '1 if a else [1 +]',
    '1 if a else {+}': '1 if a else {+}',
    '1 if a else (b +) c': '1 if a else (b +) c',
    '1 if a else (1 +).x': '1 if a else (1 +).x',
    '1 if a else -(1 +)': '1 if a else -(1 +)',
    '1 if a else not': '1 if a else not',
    '1 if a else not +': '1 if a else not +',
    '1 if a else await': '1 if a else await',
    '1 if a else lambda': '1 if a else lambda',
    '1 if a else lambda: +': '1 if a else lambda: +',
    '1 if a else lambda x: (1 +)': '1 if a else lambda x: (1 +)',
    '1 if a else lambda x y: 1': '1 if a else lambda x y: 1',
    '1 if a else [1 for x in]': '1 if a else [1 for x in]',
    '1 if a else (b := 1 +)': '1 if a else (b := 1 +)',
    'b if c else 1 if a else +': 'b if c else 1 if a else +',
    '1 if a else b if c else +': '1 if a else b if c else +',
    "'s' if a else (1 +)": "'s' if a else (1 +)",
    '1 if a else ': '1 if a else ',
    '1 if a else pass': '1 if a else pass',
    '1 if a else *b': '1 if a else *b',
    # Wherever the conditional is.
    'x = 1 if a else (1 +)': 'x = 1 if a else (1 +)',
    'f(1 if a else +)': 'f(1 if a else +)',
    '[1 if a else (1 +)]': '[1 if a else (1 +)]',
    '{1: 1 if a else (1 +)}': '{1: 1 if a else (1 +)}',
    'z[1 if a else +]': 'z[1 if a else +]',
    'if 1 if a else +: pass': 'if 1 if a else +: pass',
    'return 1 if a else (1 +)': 'return 1 if a else (1 +)',
    'lambda: 1 if a else +': 'lambda: 1 if a else +',
    'f(k=1 if a else (1 +))': 'f(k=1 if a else (1 +))',
    '[i for i in z if 1 if a else +]': '[i for i in z if 1 if a else +]',
    'del 1 if a else (1 +)': 'del 1 if a else (1 +)',
    'f"{1 if a else (1 +)}"': 'f"{1 if a else (1 +)}"',
    'foo c if a else (1 +)': 'foo c if a else (1 +)',
    # An expression that parses in part.
    '1 if a else b +': '1 if a else b +',
    '1 if a else b c': '1 if a else b c',
    '1 if a else None +': '1 if a else None +',
    '1 if a else (yield) +': '1 if a else (yield) +',
    '1 if a else b.1': '1 if a else b.1',
    '1 if a else b(+)': '1 if a else b(+)',
    '1 if a else z[+]': '1 if a else z[+]',
    '1 if a else not b +': '1 if a else not b +',
    '1 if a else lambda: b +': '1 if a else lambda: b +',
    # An error of its own.
    '1 if a else (b c)': '1 if a else (b c)',
    '1 if a else f(b c)': '1 if a else f(b c)',
    '1 if a else (b if c)': '1 if a else (b if c)',
    '1 if a else b if c': '1 if a else b if c',
    '1 if a else {1: }': '1 if a else {1: }',
    '1 if a else (1 if a else (1 +))': '1 if a else (1 if a else (1 +))',
    '1 if a else print 1': '1 if a else print 1',
    "1 if a else 's' b 't'": "1 if a else 's' b 't'",
    # Hidden by a string that opens an expression, or read already.
    "f('s' [1 if a else (1 +)])": "f('s' [1 if a else (1 +)])",
    'foo c if a else b if c else +': 'foo c if a else b if c else +',
    'foo b if c else 1 if a else (1 +)': 'foo b if c else 1 if a else (1 +)',
    # Conditionals.
    '1 if a else (b)': '1 if a else (b)',
    '1 if a else not b if c else -d': '1 if a else not b if c else -d',
    '1 if a else lambda: b': '1 if a else lambda: b',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    '1 if a else +': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 14),
    '1 if a else - -': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 14),
    '1 if a else (1 +)': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 14),
    '1 if a else [1 +]': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 14),
    '1 if a else {+}': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 14),
    '1 if a else (b +) c': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 14),
    '1 if a else (1 +).x': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 14),
    '1 if a else -(1 +)': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 14),
    '1 if a else not': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 16),
    '1 if a else not +': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 16),
    '1 if a else await': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 18),
    '1 if a else lambda': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 19),
    '1 if a else lambda: +': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 19),
    '1 if a else lambda x: (1 +)': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 19),
    '1 if a else lambda x y: 1': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 19),
    '1 if a else [1 for x in]': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 14),
    '1 if a else (b := 1 +)': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 14),
    'b if c else 1 if a else +': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 25, 1, 26),
    '1 if a else b if c else +': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 25, 1, 26),
    "'s' if a else (1 +)": ('SyntaxError', "expected expression after 'else', but statement is given", 1, 15, 1, 16),
    '1 if a else ': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 14),
    '1 if a else pass': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 17),
    '1 if a else *b': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 13, 1, 14),
    'x = 1 if a else (1 +)': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 17, 1, 18),
    'f(1 if a else +)': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 15, 1, 16),
    '[1 if a else (1 +)]': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 14, 1, 15),
    '{1: 1 if a else (1 +)}': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 17, 1, 18),
    'z[1 if a else +]': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 15, 1, 16),
    'if 1 if a else +: pass': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 16, 1, 17),
    'return 1 if a else (1 +)': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 20, 1, 21),
    'lambda: 1 if a else +': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 21, 1, 22),
    'f(k=1 if a else (1 +))': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 17, 1, 18),
    '[i for i in z if 1 if a else +]': ('SyntaxError', 'invalid syntax', 1, 25, 1, 29),
    'del 1 if a else (1 +)': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 17, 1, 18),
    'f"{1 if a else (1 +)}"': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 16, 1, 17),
    'foo c if a else (1 +)': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 17, 1, 18),
    '1 if a else b +': ('SyntaxError', 'invalid syntax', 1, 16, 1, 17),
    '1 if a else b c': ('SyntaxError', 'invalid syntax', 1, 15, 1, 16),
    '1 if a else None +': ('SyntaxError', 'invalid syntax', 1, 19, 1, 20),
    '1 if a else (yield) +': ('SyntaxError', 'invalid syntax', 1, 22, 1, 23),
    '1 if a else b.1': ('SyntaxError', 'invalid syntax', 1, 14, 1, 16),
    '1 if a else b(+)': ('SyntaxError', 'invalid syntax', 1, 16, 1, 17),
    '1 if a else z[+]': ('SyntaxError', 'invalid syntax', 1, 16, 1, 17),
    '1 if a else not b +': ('SyntaxError', 'invalid syntax', 1, 20, 1, 21),
    '1 if a else lambda: b +': ('SyntaxError', 'invalid syntax', 1, 24, 1, 25),
    '1 if a else (b c)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 14, 1, 17),
    '1 if a else f(b c)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 15, 1, 18),
    '1 if a else (b if c)': ('SyntaxError', "expected 'else' after 'if' expression", 1, 14, 1, 20),
    '1 if a else b if c': ('SyntaxError', "expected 'else' after 'if' expression", 1, 13, 1, 19),
    '1 if a else {1: }': ('SyntaxError', "expression expected after dictionary key and ':'", 1, 15, 1, 16),
    '1 if a else (1 if a else (1 +))': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 26, 1, 27),
    '1 if a else print 1': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 13, 1, 20),
    "1 if a else 's' b 't'": ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 1, 17, 1, 18),
    "f('s' [1 if a else (1 +)])": ('SyntaxError', 'invalid syntax', 1, 24, 1, 25),
    'foo c if a else b if c else +': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'foo b if c else 1 if a else (1 +)': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    '1 if a else (b)': 'compiled',
    '1 if a else not b if c else -d': 'compiled',
    '1 if a else lambda: b': 'compiled',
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
