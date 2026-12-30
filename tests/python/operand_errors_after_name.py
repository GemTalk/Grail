"""The errors a name's operand holds, where two expressions stand side by side.

In its error pass CPython tries ``invalid_legacy_expression: a=NAME !'('
b=star_expressions`` at every name.  The hint it draws is for ``print`` and
``exec``, but it parses b after any name, with the error rules on, before it
looks at the name.  So an error of b's own is the one reported:

- ``foo a if x`` is "expected 'else' after 'if' expression" (#3474);
- ``f(match a b)`` is the missing comma between a and b (#3536).

Grail said plain "invalid syntax" at the operand's first token.

Some errors in b stay hidden, because CPython has already parsed those tokens
with the error rules off and kept the answer: ``x = foo a [b c]`` is plain
invalid syntax, and so is ``foo 's' [b c]``.  And where an f-string ends inside
a replacement field, CPython's lexer raises its own error as soon as a rule
reads that far: ``f'{foo a if b'`` is "expecting '}'".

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
    # A conditional after a name (#3474).
    'foo a if x': 'foo a if x',
    'y = foo a if x': 'y = foo a if x',
    'return foo a if x': 'return foo a if x',
    'x = 1; case a if x': 'x = 1; case a if x',
    'foo "s" if x': 'foo "s" if x',
    'foo a, b if x': 'foo a, b if x',
    'foo a b if x': 'foo a b if x',
    'x: foo a if b': 'x: foo a if b',
    'foo a if b else: pass': 'foo a if b else: pass',
    'foo pass if a else b': 'foo pass if a else b',
    'x = foo break if a else b': 'x = foo break if a else b',
    'foo bar continue if a else b': 'foo bar continue if a else b',
    'print a b if x': 'print a b if x',
    'foo *a, b if c': 'foo *a, b if c',
    'f(foo a, b if c)': 'f(foo a, b if c)',
    'x = 1; match a if x': 'x = 1; match a if x',
    'match a b if c': 'match a b if c',
    'match bar a, b if c': 'match bar a, b if c',
    'def g(p=foo a if b): pass': 'def g(p=foo a if b): pass',
    # A lambda after a name.
    'foo lambda (x): a': 'foo lambda (x): a',
    'x = foo lambda (x): a': 'x = foo lambda (x): a',
    # A missing comma after a soft keyword (#3536).
    'f(match a b, c)': 'f(match a b, c)',
    'f(match a, b c)': 'f(match a, b c)',
    'f(match a b)': 'f(match a b)',
    'f(match a.b c)': 'f(match a.b c)',
    '[match a b]': '[match a b]',
    '(case a b)': '(case a b)',
    '{_ a b}': '{_ a b}',
    'x = (type a b, c)': 'x = (type a b, c)',
    'f(match a b, (c)': 'f(match a b, (c)',
    'f(match a if b c)': 'f(match a if b c)',
    'f(type a[T] b)': 'f(type a[T] b)',
    'f(match [1] a b)': 'f(match [1] a b)',
    'f(match foo a b)': 'f(match foo a b)',
    'x = match a [b c]': 'x = match a [b c]',
    'x = match a print b': 'x = match a print b',
    "x = match 's' b, [c d]": "x = match 's' b, [c d]",
    # Fields of an f-string after a soft keyword.
    'case f"{a b}"': 'case f"{a b}"',
    'x = 1; match f"{a b}"': 'x = 1; match f"{a b}"',
    '_ f"{a b}"': '_ f"{a b}"',
    'case f"{a = 1}"': 'case f"{a = 1}"',
    # The operand's string runs on to another string.
    "foo 's' bar 't'": "foo 's' bar 't'",
    "print 's' bar 't'": "print 's' bar 't'",
    "foo b's' bar 't'": "foo b's' bar 't'",
    'b"a" x "c"': 'b"a" x "c"',
    'f(b"a" x "c")': 'f(b"a" x "c")',
    # Before a format spec's colon a conditional needs no else (#3485).
    'f"{a if b:x}"': 'f"{a if b:x}"',
    'f"{(a) if b:x}"': 'f"{(a) if b:x}"',
    'f"{match a if b:x}"': 'f"{match a if b:x}"',
    'f"{foo a if b:x}"': 'f"{foo a if b:x}"',
    'f"{a if b!r}"': 'f"{a if b!r}"',
    'f"{foo a, b if c}"': 'f"{foo a, b if c}"',
    # An f-string that ends inside a field: the rule meets the end first.
    "f'{a, b c'": "f'{a, b c'",
    "f'{a if b'": "f'{a if b'",
    "f'{foo a if b'": "f'{foo a if b'",
    "x = f'{foo a' + 'y'": "x = f'{foo a' + 'y'",
    "f'{a b='": "f'{a b='",
    # An f-string is not a STRING token.
    "f(foo f's' b)": "f(foo f's' b)",
    "f(foo 's' b)": "f(foo 's' b)",
    # What CPython has already read with the error rules off stays hidden.
    'foo a [b c]': 'foo a [b c]',
    'x = foo a [b c]': 'x = foo a [b c]',
    'x = foo a (b c)': 'x = foo a (b c)',
    'foo a, [b c]': 'foo a, [b c]',
    "foo 's' [b c]": "foo 's' [b c]",
    "f(foo 's' (b c))": "f(foo 's' (b c))",
    "foo 's'.x [b c]": "foo 's'.x [b c]",
    "foo 's' [b] if c": "foo 's' [b] if c",
    # Only a name has an operand.
    'x.y a if x': 'x.y a if x',
    '1 a if x': '1 a if x',
    'f() a if x': 'f() a if x',
    'foo.y pass if a else b': 'foo.y pass if a else b',
    'if foo a if x: pass': 'if foo a if x: pass',
    'f(foo a b, c)': 'f(foo a b, c)',
    'foo a b': 'foo a b',
    'match a = 1 (': 'match a = 1 (',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}
# A single input puts its tokens back after an alias is rewritten.
RESULTS['single input'] = error_of('type A[T] = list[T]; foo a if b', 'single')
RESULTS['single input, an open bracket'] = error_of('type A[T] = list[T]; f(', 'single')

EXPECTED = {
    'foo a if x': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 1, 11),
    'y = foo a if x': ('SyntaxError', "expected 'else' after 'if' expression", 1, 9, 1, 15),
    'return foo a if x': ('SyntaxError', "expected 'else' after 'if' expression", 1, 12, 1, 18),
    'x = 1; case a if x': ('SyntaxError', "expected 'else' after 'if' expression", 1, 13, 1, 19),
    'foo "s" if x': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 1, 13),
    'foo a, b if x': ('SyntaxError', "expected 'else' after 'if' expression", 1, 8, 1, 14),
    'foo a b if x': ('SyntaxError', "expected 'else' after 'if' expression", 1, 7, 1, 13),
    'x: foo a if b': ('SyntaxError', "expected 'else' after 'if' expression", 1, 8, 1, 14),
    'foo a if b else: pass': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 16, 1, 17),
    'foo pass if a else b': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 5, 1, 9),
    'x = foo break if a else b': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 9, 1, 14),
    'foo bar continue if a else b': ('SyntaxError', "expected expression before 'if', but statement is given", 1, 9, 1, 17),
    'print a b if x': ('SyntaxError', "expected 'else' after 'if' expression", 1, 9, 1, 15),
    'foo *a, b if c': ('SyntaxError', "expected 'else' after 'if' expression", 1, 9, 1, 15),
    'f(foo a, b if c)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 8),
    'x = 1; match a if x': ('SyntaxError', "expected 'else' after 'if' expression", 1, 14, 1, 20),
    'match a b if c': ('SyntaxError', "expected 'else' after 'if' expression", 1, 9, 1, 15),
    'match bar a, b if c': ('SyntaxError', "expected 'else' after 'if' expression", 1, 14, 1, 20),
    'def g(p=foo a if b): pass': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 14),
    'foo lambda (x): a': ('SyntaxError', 'Lambda expression parameters cannot be parenthesized', 1, 12, 1, 15),
    'x = foo lambda (x): a': ('SyntaxError', 'Lambda expression parameters cannot be parenthesized', 1, 16, 1, 19),
    'f(match a b, c)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12),
    'f(match a, b c)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 15),
    'f(match a b)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12),
    'f(match a.b c)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 14),
    '[match a b]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11),
    '(case a b)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10),
    '{_ a b}': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 7),
    'x = (type a b, c)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14),
    'f(match a b, (c)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12),
    'f(match a if b c)': ('SyntaxError', "expected 'else' after 'if' expression", 1, 9, 1, 15),
    'f(type a[T] b)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 14),
    'f(match [1] a b)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 14),
    'f(match foo a b)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 14),
    'x = match a [b c]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 14, 1, 17),
    'x = match a print b': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 13, 1, 20),
    "x = match 's' b, [c d]": ('SyntaxError', 'invalid syntax', 1, 11, 1, 14),
    'case f"{a b}"': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12),
    'x = 1; match f"{a b}"': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 17, 1, 20),
    '_ f"{a b}"': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9),
    'case f"{a = 1}"': ('SyntaxError', "f-string: expecting '!', or ':', or '}'", 1, 13, 1, 14),
    "foo 's' bar 't'": ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 1, 9, 1, 12),
    "print 's' bar 't'": ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 1, 11, 1, 14),
    "foo b's' bar 't'": ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 1, 10, 1, 13),
    'b"a" x "c"': ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 1, 6, 1, 7),
    'f(b"a" x "c")': ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 1, 8, 1, 9),
    'f"{a if b:x}"': ('SyntaxError', "f-string: expecting '=', or '!', or ':', or '}'", 1, 6, 1, 8),
    'f"{(a) if b:x}"': ('SyntaxError', "f-string: expecting '=', or '!', or ':', or '}'", 1, 8, 1, 10),
    'f"{match a if b:x}"': ('SyntaxError', "f-string: expecting '=', or '!', or ':', or '}'", 1, 10, 1, 11),
    'f"{foo a if b:x}"': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 9),
    'f"{a if b!r}"': ('SyntaxError', "expected 'else' after 'if' expression", 1, 4, 1, 10),
    'f"{foo a, b if c}"': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 9),
    "f'{a, b c'": ('SyntaxError', "f-string: expecting '}'", 1, 10, 1, 10),
    "f'{a if b'": ('SyntaxError', "f-string: expecting '}'", 1, 9, 1, 9),
    "f'{foo a if b'": ('SyntaxError', "f-string: expecting '}'", 1, 13, 1, 13),
    "x = f'{foo a' + 'y'": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 13),
    "f'{a b='": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 7),
    "f(foo f's' b)": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 11),
    "f(foo 's' b)": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 12),
    'foo a [b c]': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'x = foo a [b c]': ('SyntaxError', 'invalid syntax', 1, 9, 1, 10),
    'x = foo a (b c)': ('SyntaxError', 'invalid syntax', 1, 9, 1, 10),
    'foo a, [b c]': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12),
    "foo 's' [b c]": ('SyntaxError', 'invalid syntax', 1, 5, 1, 8),
    "f(foo 's' (b c))": ('SyntaxError', 'invalid syntax', 1, 7, 1, 10),
    "foo 's'.x [b c]": ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 15),
    "foo 's' [b] if c": ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 1, 17),
    'x.y a if x': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    '1 a if x': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    'f() a if x': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'foo.y pass if a else b': ('SyntaxError', 'invalid syntax', 1, 7, 1, 11),
    'if foo a if x: pass': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'f(foo a b, c)': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 8),
    'foo a b': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'match a = 1 (': ('SyntaxError', "'(' was never closed", 1, 13, 1, 0),
    'single input': ('SyntaxError', "expected 'else' after 'if' expression", 1, 26, 1, 32),
    'single input, an open bracket': ('SyntaxError', "'(' was never closed", 1, 23, 1, 0),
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
