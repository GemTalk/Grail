"""Errors that a string opening an expression hides (#3604).

In its error pass CPython first tries, at every string that opens an
expression, ``STRING (!STRING expression_without_invalid)+ STRING``: two
strings with something between them.  It reads what follows the string with
its error rules off, and remembers each expression it reads.  When the parse
comes to those tokens again it gets the remembered answers, so the rules for a
missing comma, a conditional with no else, and Python 2's print never run
there.  ``f('s' [b c])`` is plain invalid syntax, where ``f(x [b c])`` is the
missing comma.

What stays visible:

- an error the first reading did not reach: ``f('s' [1:b c])``;
- an error in the brackets of a string that is read as a target first:
  ``x = 's' [b c]``;
- an error after a string that is an operand: ``f(a + 's' [b c])``;
- an error of another rule, as in ``[(x = 1)]`` and ``{b: }``.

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
    # Hidden: the string opens an expression, and brackets follow it.
    "f('s' [b c])": "f('s' [b c])",
    "f(1, 's' [b c])": "f(1, 's' [b c])",
    "f(k='s' [b c])": "f(k='s' [b c])",
    "f('s' (b c))": "f('s' (b c))",
    "f(b's' [b c])": "f(b's' [b c])",
    "f('s' f't' [b c])": "f('s' f't' [b c])",
    "['s' [b c]]": "['s' [b c]]",
    "{'s' [b c]}": "{'s' [b c]}",
    "{1: 's' [b c]}": "{1: 's' [b c]}",
    "x['s' [b c]]": "x['s' [b c]]",
    "return 's' [b c]": "return 's' [b c]",
    "if 's' [b c]: pass": "if 's' [b c]: pass",
    "match 's' [b c]:": "match 's' [b c]:",
    "for a in 's' [b c]: pass": "for a in 's' [b c]: pass",
    "x: 's' [b c]": "x: 's' [b c]",
    "x: int = 's' [b c]": "x: int = 's' [b c]",
    "x += 's' [b c]": "x += 's' [b c]",
    "lambda: 's' [b c]": "lambda: 's' [b c]",
    "x = ['s' [b c]]": "x = ['s' [b c]]",
    "x = f('s' [b c])": "x = f('s' [b c])",
    # The other rules it hides.
    "f('s' [b if c])": "f('s' [b if c])",
    "f('s' [b if c else])": "f('s' [b if c else])",
    "f('s' [print b])": "f('s' [print b])",
    "f('s' ['a' x 'b'])": "f('s' ['a' x 'b'])",
    "f('s' [foo b if c])": "f('s' [foo b if c])",
    "f('s' [pass if b else c])": "f('s' [pass if b else c])",
    "print 's' [b c]": "print 's' [b c]",
    # However deep, and in whatever follows the string.
    "f('s' [(b c)])": "f('s' [(b c)])",
    "f('s' [f(b c)])": "f('s' [f(b c)])",
    "f('s' [b, c d])": "f('s' [b, c d])",
    "f('s' [b] [c d])": "f('s' [b] [c d])",
    "f('s' [b] + [c d])": "f('s' [b] + [c d])",
    "f('s' + (b c))": "f('s' + (b c))",
    "f('s' - a[b c])": "f('s' - a[b c])",
    "f('s' + [print b])": "f('s' + [print b])",
    "f('s' [lambda: b c])": "f('s' [lambda: b c])",
    # Visible: the first reading stopped before it.
    "f('s' [1:b c])": "f('s' [1:b c])",
    "f('s' [*b c])": "f('s' [*b c])",
    "f('s' (k=b c))": "f('s' (k=b c))",
    "f('s'.x[b c])": "f('s'.x[b c])",
    "f('s' * (b c))": "f('s' * (b c))",
    "f('s' in (b c))": "f('s' in (b c))",
    "f('s' [b], [c d])": "f('s' [b], [c d])",
    "foo 's' [1:b c]": "foo 's' [1:b c]",
    # Visible: an f-string is not a STRING token, and two strings are no rule's.
    "f(f's' [b c])": "f(f's' [b c])",
    "f('s' 't' [b c])": "f('s' 't' [b c])",
    # Visible: read as a target first, as far as a target goes.
    "'s' [b c]": "'s' [b c]",
    "x = 's' [b c]": "x = 's' [b c]",
    "x = y = 's' (b if c)": "x = y = 's' (b if c)",
    "a, 's' [b c]": "a, 's' [b c]",
    "x = 1; 's' [print b]": "x = 1; 's' [print b]",
    "del 's' [b c]": "del 's' [b c]",
    "with a as 's' [b c]: pass": "with a as 's' [b c]: pass",
    "for 's' [b c] in y: pass": "for 's' [b c] in y: pass",
    "('s' [b c])": "('s' [b c])",
    "x = 's' f't' [b c]": "x = 's' f't' [b c]",
    "del 's' 't' [b c]": "del 's' 't' [b c]",
    "x = 's' + [b c]": "x = 's' + [b c]",
    "f(x), 's' [b c]": "f(x), 's' [b c]",
    "x = ('s' [b c])": "x = ('s' [b c])",
    # Visible: the string is an operand, which is no expression.
    "f(a + 's' [b c])": "f(a + 's' [b c])",
    "f(not 's' [b c])": "f(not 's' [b c])",
    "x = a if 's' [b c]": "x = a if 's' [b c]",
    "[a for a in 's' [b c]]": "[a for a in 's' [b c]]",
    "[a for a in b if 's' [b c]]": "[a for a in b if 's' [b c]]",
    # Visible: another rule's error.
    "f('s' [(x = 1)])": "f('s' [(x = 1)])",
    "f('s' [{b: }])": "f('s' [{b: }])",
    "f('s' [b.c := 1])": "f('s' [b.c := 1])",
    "foo 's' [(x = 1)]": "foo 's' [(x = 1)]",
    # Hidden from a name's operand, below an operator or a call.
    "foo 's' [-(x = 1)]": "foo 's' [-(x = 1)]",
    "foo 's' [f(b.c = 1)]": "foo 's' [f(b.c = 1)]",
    "foo 's' [f'{b c}']": "foo 's' [f'{b c}']",
    # Two strings with something in brackets between them.
    "'a' (x) 'a'": "'a' (x) 'a'",
    "f('a' (x) 'a')": "f('a' (x) 'a')",
    "f('a' [x] y 'a')": "f('a' [x] y 'a')",
    "f('a' (x) (y) 'a')": "f('a' (x) (y) 'a')",
    "f('a' (x, y) 'a')": "f('a' (x, y) 'a')",
    "match 'a' x 'a':": "match 'a' x 'a':",
    "f('a' [b c] 'a')": "f('a' [b c] 'a')",
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    "f('s' [b c])": ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    "f(1, 's' [b c])": ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    "f(k='s' [b c])": ('SyntaxError', 'invalid syntax', 1, 12, 1, 13),
    "f('s' (b c))": ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    "f(b's' [b c])": ('SyntaxError', 'invalid syntax', 1, 11, 1, 12),
    "f('s' f't' [b c])": ('SyntaxError', 'invalid syntax', 1, 15, 1, 16),
    "['s' [b c]]": ('SyntaxError', 'invalid syntax', 1, 9, 1, 10),
    "{'s' [b c]}": ('SyntaxError', 'invalid syntax', 1, 9, 1, 10),
    "{1: 's' [b c]}": ('SyntaxError', 'invalid syntax', 1, 12, 1, 13),
    "x['s' [b c]]": ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    "return 's' [b c]": ('SyntaxError', 'invalid syntax', 1, 15, 1, 16),
    "if 's' [b c]: pass": ('SyntaxError', 'invalid syntax', 1, 11, 1, 12),
    "match 's' [b c]:": ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    "for a in 's' [b c]: pass": ('SyntaxError', 'invalid syntax', 1, 17, 1, 18),
    "x: 's' [b c]": ('SyntaxError', 'invalid syntax', 1, 11, 1, 12),
    "x: int = 's' [b c]": ('SyntaxError', 'invalid syntax', 1, 17, 1, 18),
    "x += 's' [b c]": ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    "lambda: 's' [b c]": ('SyntaxError', 'invalid syntax', 1, 16, 1, 17),
    "x = ['s' [b c]]": ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    "x = f('s' [b c])": ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    "f('s' [b if c])": ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    "f('s' [b if c else])": ('SyntaxError', 'invalid syntax', 1, 19, 1, 20),
    "f('s' [print b])": ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    "f('s' ['a' x 'b'])": ('SyntaxError', 'invalid syntax', 1, 12, 1, 13),
    "f('s' [foo b if c])": ('SyntaxError', 'invalid syntax', 1, 12, 1, 13),
    "f('s' [pass if b else c])": ('SyntaxError', 'invalid syntax', 1, 8, 1, 12),
    "print 's' [b c]": ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 10),
    "f('s' [(b c)])": ('SyntaxError', 'invalid syntax', 1, 11, 1, 12),
    "f('s' [f(b c)])": ('SyntaxError', 'invalid syntax', 1, 12, 1, 13),
    "f('s' [b, c d])": ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    "f('s' [b] [c d])": ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    "f('s' [b] + [c d])": ('SyntaxError', 'invalid syntax', 1, 16, 1, 17),
    "f('s' + (b c))": ('SyntaxError', 'invalid syntax', 1, 12, 1, 13),
    "f('s' - a[b c])": ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    "f('s' + [print b])": ('SyntaxError', 'invalid syntax', 1, 16, 1, 17),
    "f('s' [lambda: b c])": ('SyntaxError', 'invalid syntax', 1, 18, 1, 19),
    "f('s' [1:b c])": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13),
    "f('s' [*b c])": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12),
    "f('s' (k=b c))": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13),
    "f('s'.x[b c])": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12),
    "f('s' * (b c))": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13),
    "f('s' in (b c))": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14),
    "f('s' [b], [c d])": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 13, 1, 16),
    "foo 's' [1:b c]": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 15),
    "f(f's' [b c])": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12),
    "f('s' 't' [b c])": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 15),
    "'s' [b c]": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9),
    "x = 's' [b c]": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13),
    "x = y = 's' (b if c)": ('SyntaxError', "expected 'else' after 'if' expression", 1, 14, 1, 20),
    "a, 's' [b c]": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12),
    "x = 1; 's' [print b]": ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 13, 1, 20),
    "del 's' [b c]": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13),
    "with a as 's' [b c]: pass": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 16, 1, 19),
    "for 's' [b c] in y: pass": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13),
    "('s' [b c])": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10),
    "x = 's' f't' [b c]": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 15, 1, 18),
    "del 's' 't' [b c]": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 14, 1, 17),
    "x = 's' + [b c]": ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    "f(x), 's' [b c]": ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    "x = ('s' [b c])": ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    "f(a + 's' [b c])": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 15),
    "f(not 's' [b c])": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 15),
    "x = a if 's' [b c]": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 15, 1, 18),
    "[a for a in 's' [b c]]": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 18, 1, 21),
    "[a for a in b if 's' [b c]]": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 23, 1, 26),
    "f('s' [(x = 1)])": ('SyntaxError', "invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 9, 1, 14),
    "f('s' [{b: }])": ('SyntaxError', "expression expected after dictionary key and ':'", 1, 10, 1, 11),
    "f('s' [b.c := 1])": ('SyntaxError', 'cannot use assignment expressions with attribute', 1, 8, 1, 11),
    "foo 's' [(x = 1)]": ('SyntaxError', "invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 11, 1, 16),
    "foo 's' [-(x = 1)]": ('SyntaxError', 'invalid syntax', 1, 5, 1, 8),
    "foo 's' [f(b.c = 1)]": ('SyntaxError', 'invalid syntax', 1, 5, 1, 8),
    "foo 's' [f'{b c}']": ('SyntaxError', 'invalid syntax', 1, 5, 1, 8),
    "'a' (x) 'a'": ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 1, 6, 1, 7),
    "f('a' (x) 'a')": ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 1, 8, 1, 9),
    "f('a' [x] y 'a')": ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 1, 7, 1, 12),
    "f('a' (x) (y) 'a')": ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 1, 7, 1, 14),
    "f('a' (x, y) 'a')": ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 1, 7, 1, 13),
    "match 'a' x 'a':": ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 1, 11, 1, 12),
    "f('a' [b c] 'a')": ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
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
