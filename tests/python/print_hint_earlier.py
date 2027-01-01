"""A valid ``print -1`` before a syntax error (#3785).

Once a parse fails, CPython parses the source again from the start with its
error rules on.  invalid_legacy_expression then takes ``print`` and what
follows it at any expression, so an earlier ``print -1``, ``print *b``,
``print + b`` or ``print [b]``, valid as an operation on the name, is the
error reported.  Grail reported the later one.

An error CPython raises without those rules, as its tokenizer and compiler
do, still comes first, and a ``print`` that is an operand or a target is not
read so.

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
    # On an earlier line.
    'print -1\nx y': 'print -1\nx y',
    'print *b\nx y': 'print *b\nx y',
    'print + b\nx y': 'print + b\nx y',
    'print [b]\nx y': 'print [b]\nx y',
    'exec -b, c\nx y': 'exec -b, c\nx y',
    'print -b if c else d\nx y': 'print -b if c else d\nx y',
    'x = 1\nprint -1\ny = 2\n  z': 'x = 1\nprint -1\ny = 2\n  z',
    'print -1\nif x:\ny': 'print -1\nif x:\ny',
    'print -1\ndef f:\n  pass': 'print -1\ndef f:\n  pass',
    'print -1\nprint 2': 'print -1\nprint 2',
    'print -1; x y': 'print -1; x y',
    # On the line of the error.
    'print *b +': 'print *b +',
    'print -1 = 2': 'print -1 = 2',
    'f(print -1) = 2': 'f(print -1) = 2',
    'x = print -1 = 2': 'x = print -1 = 2',
    'print [b] = 1 = 2': 'print [b] = 1 = 2',
    'print [b] :': 'print [b] :',
    'f(a=print -1, b)': 'f(a=print -1, b)',
    # Where an expression starts.
    'x = [a, print *b]; x y': 'x = [a, print *b]; x y',
    'f(k=print -1); x y': 'f(k=print -1); x y',
    'f(*print -1); x y': 'f(*print -1); x y',
    'z[1:print -1]; x y': 'z[1:print -1]; x y',
    '{1: print [b]}; x y': '{1: print [b]}; x y',
    'lambda a=print -1: b; x y': 'lambda a=print -1: b; x y',
    'a if b else print -1; x y': 'a if b else print -1; x y',
    '(x := print -1); x y': '(x := print -1); x y',
    'x := print -1; x y': 'x := print -1; x y',
    'return print -1; x y': 'return print -1; x y',
    'assert a, print -1; x y': 'assert a, print -1; x y',
    'raise a from print -1; x y': 'raise a from print -1; x y',
    '@print -1\ndef f(): x y': '@print -1\ndef f(): x y',
    'def f(a: print [b]) -> c: x y': 'def f(a: print [b]) -> c: x y',
    'for i in print [b]: x y': 'for i in print [b]: x y',
    'with print [b] as c: x y': 'with print [b] as c: x y',
    'match print -1:\n  case a: x y': 'match print -1:\n  case a: x y',
    'match a:\n  case b if print -1: x y': 'match a:\n  case b if print -1: x y',
    'try: pass\nexcept print -1: x y': 'try: pass\nexcept print -1: x y',
    'import a as print [b]': 'import a as print [b]',
    'del print -1': 'del print -1',
    'for print *b in c: pass': 'for print *b in c: pass',
    'x: print [b] = 1; x y': 'x: print [b] = 1; x y',
    # The innermost is read first.
    'print -1, print -2; x y': 'print -1, print -2; x y',
    'print [print *b]; x y': 'print [print *b]; x y',
    # An error inside the operand, or in braces after it, comes first.
    'print -(b c)': 'print -(b c)',
    'print -a {b c}': 'print -a {b c}',
    'print [*(a b)]': 'print [*(a b)]',
    '(print -1 b)': '(print -1 b)',
    'print -a if b c': 'print -a if b c',
    # Not where an expression starts.
    'a + print -1; x y': 'a + print -1; x y',
    'not print -1; x y': 'not print -1; x y',
    'a if print -1 else b; x y': 'a if print -1 else b; x y',
    'a.print -1; x y': 'a.print -1; x y',
    '(print) -1; x y': '(print) -1; x y',
    'print(-1); x y': 'print(-1); x y',
    'print % b; x y': 'print % b; x y',
    'print [1:2]; x y': 'print [1:2]; x y',
    '[x for x in print -1]; x y': '[x for x in print -1]; x y',
    'import print; x y': 'import print; x y',
    'def f(print -1): pass': 'def f(print -1): pass',
    # A target.
    'print [b] = 1; x y': 'print [b] = 1; x y',
    'print [b] = 1 +': 'print [b] = 1 +',
    'c = print [b].d = 1; x y': 'c = print [b].d = 1; x y',
    'print [b] += 1; x y': 'print [b] += 1; x y',
    'print [b]: c = 1; x y': 'print [b]: c = 1; x y',
    'del a, print [b]; x y': 'del a, print [b]; x y',
    'for print [b] in c: x y': 'for print [b] in c: x y',
    'with a as print [b]: x y': 'with a as print [b]: x y',
    'if a: print [b] = 1; x y': 'if a: print [b] = 1; x y',
    # An error raised without the error rules.
    'print -1\nx = (b': 'print -1\nx = (b',
    'print -1\nx = 1a': 'print -1\nx = 1a',
    'print -1\nx = "abc': 'print -1\nx = "abc',
    'print -1\nb"a" "c"': 'print -1\nb"a" "c"',
    'print -1\nf"{"': 'print -1\nf"{"',
    'print -1\nx = {1: }': 'print -1\nx = {1: }',
    'print -1\nreturn': 'print -1\nreturn',
    'if print -1: pass\nelse y': 'if print -1: pass\nelse y',
    'print -1\nelse y': 'print -1\nelse y',
    # After the error.
    'x y\nprint -1': 'x y\nprint -1',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    'print -1\nx y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 9),
    'print *b\nx y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 9),
    'print + b\nx y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 10),
    'print [b]\nx y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 10),
    'exec -b, c\nx y': ('SyntaxError', "Missing parentheses in call to 'exec'. Did you mean exec(...)?", 1, 1, 1, 11),
    'print -b if c else d\nx y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 21),
    'x = 1\nprint -1\ny = 2\n  z': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 2, 1, 2, 9),
    'print -1\nif x:\ny': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 9),
    'print -1\ndef f:\n  pass': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 9),
    'print -1\nprint 2': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 9),
    'print -1; x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 9),
    'print *b +': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 9),
    'print -1 = 2': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 9),
    'f(print -1) = 2': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 11),
    'x = print -1 = 2': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 5, 1, 13),
    'print [b] = 1 = 2': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 10),
    'print [b] :': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 10),
    'f(a=print -1, b)': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 5, 1, 16),
    'x = [a, print *b]; x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 9, 1, 17),
    'f(k=print -1); x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 5, 1, 13),
    'f(*print -1); x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 4, 1, 12),
    'z[1:print -1]; x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 5, 1, 13),
    '{1: print [b]}; x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 5, 1, 14),
    'lambda a=print -1: b; x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 10, 1, 18),
    'a if b else print -1; x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 13, 1, 21),
    '(x := print -1); x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 7, 1, 15),
    'x := print -1; x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 6, 1, 14),
    'return print -1; x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 8, 1, 16),
    'assert a, print -1; x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 11, 1, 19),
    'raise a from print -1; x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 14, 1, 22),
    '@print -1\ndef f(): x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 2, 1, 10),
    'def f(a: print [b]) -> c: x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 10, 1, 19),
    'for i in print [b]: x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 10, 1, 19),
    'with print [b] as c: x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 6, 1, 15),
    'match print -1:\n  case a: x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 7, 1, 15),
    'match a:\n  case b if print -1: x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 2, 13, 2, 21),
    'try: pass\nexcept print -1: x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 2, 8, 2, 16),
    'import a as print [b]': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 13, 1, 22),
    'del print -1': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 5, 1, 13),
    'for print *b in c: pass': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 5, 1, 13),
    'x: print [b] = 1; x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 4, 1, 13),
    'print -1, print -2; x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 11, 1, 19),
    'print [print *b]; x y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 8, 1, 16),
    'print -(b c)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12),
    'print -a {b c}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14),
    'print [*(a b)]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13),
    '(print -1 b)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 12),
    'print -a if b c': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 14),
    'a + print -1; x y': ('SyntaxError', 'invalid syntax', 1, 17, 1, 18),
    'not print -1; x y': ('SyntaxError', 'invalid syntax', 1, 17, 1, 18),
    'a if print -1 else b; x y': ('SyntaxError', 'invalid syntax', 1, 25, 1, 26),
    'a.print -1; x y': ('SyntaxError', 'invalid syntax', 1, 15, 1, 16),
    '(print) -1; x y': ('SyntaxError', 'invalid syntax', 1, 15, 1, 16),
    'print(-1); x y': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'print % b; x y': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'print [1:2]; x y': ('SyntaxError', 'invalid syntax', 1, 16, 1, 17),
    '[x for x in print -1]; x y': ('SyntaxError', 'invalid syntax', 1, 26, 1, 27),
    'import print; x y': ('SyntaxError', 'invalid syntax', 1, 17, 1, 18),
    'def f(print -1): pass': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'print [b] = 1; x y': ('SyntaxError', 'invalid syntax', 1, 18, 1, 19),
    'print [b] = 1 +': ('SyntaxError', 'invalid syntax', 1, 16, 1, 17),
    'c = print [b].d = 1; x y': ('SyntaxError', 'invalid syntax', 1, 24, 1, 25),
    'print [b] += 1; x y': ('SyntaxError', 'invalid syntax', 1, 19, 1, 20),
    'print [b]: c = 1; x y': ('SyntaxError', 'invalid syntax', 1, 21, 1, 22),
    'del a, print [b]; x y': ('SyntaxError', 'invalid syntax', 1, 21, 1, 22),
    'for print [b] in c: x y': ('SyntaxError', 'invalid syntax', 1, 23, 1, 24),
    'with a as print [b]: x y': ('SyntaxError', 'invalid syntax', 1, 24, 1, 25),
    'if a: print [b] = 1; x y': ('SyntaxError', 'invalid syntax', 1, 24, 1, 25),
    'print -1\nx = (b': ('SyntaxError', "'(' was never closed", 2, 5, 2, 0),
    'print -1\nx = 1a': ('SyntaxError', 'invalid decimal literal', 2, 5, 2, 5),
    'print -1\nx = "abc': ('SyntaxError', 'unterminated string literal (detected at line 2)', 2, 5, 2, 5),
    'print -1\nb"a" "c"': ('SyntaxError', 'cannot mix bytes and nonbytes literals', 2, 9, 2, 10),
    'print -1\nf"{"': ('SyntaxError', "f-string: expecting '}'", 2, 4, 2, 4),
    'print -1\nx = {1: }': ('SyntaxError', "expression expected after dictionary key and ':'", 2, 7, 2, 8),
    'print -1\nreturn': ('SyntaxError', "'return' outside function", 2, 1, 2, 7),
    'if print -1: pass\nelse y': ('SyntaxError', "expected ':'", 2, 6, 2, 7),
    'print -1\nelse y': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 9),
    'x y\nprint -1': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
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
