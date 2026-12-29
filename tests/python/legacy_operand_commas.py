"""Where a bracket never closed after a name and a comma is reported.

After a single name that is not called, CPython's error pass tries
``invalid_legacy_expression: a=NAME !'(' b=star_expressions`` for any name,
not just ``print`` and ``exec``.  ``star_expressions`` reads on across commas,
so when a later operand opens a bracket the source never closes, or leaves a
call open, the parse reaches the end of the input and the tokenizer reports
the bracket.  The same holds for a name inside an operand: in ``foo a b, (c``
the operand ``a`` is itself a name followed by ``b, (c``.

Grail read only the first operand after the name, so it reported ``invalid
syntax`` at that operand (#3520).

Not here: inside brackets a soft keyword is a plain name, and CPython raises
a missing comma in its operand before the reading inside the operand gets to
the end.  So ``f(match a b, (c)`` is ``Perhaps you forgot a comma?`` over
``a b``, where Grail reports the call's bracket (#3536).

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
    # A bracket opened in an operand after the first, never closed.
    'a bracket in the second operand': 'foo a, (b',
    'after a semicolon': 'x = 1; foo a, (b',
    'in a one-line suite': 'if x: foo a, (b',
    'after an assignment': 'x = foo a, (b',
    'in a function': 'def f():\n    foo a, (b',
    'after return': 'def f():\n    return foo a, (b',
    'a list in the third operand': 'foo a, b, [c',
    'a set display': 'foo a, {b',
    'after a starred operand': 'foo a, *b, (c',
    'a later line inside the bracket': 'foo a, (b\nx = 1',
    'print': 'print a, (b',
    'match after a semicolon': 'x = 1; match a, (b',
    'match in a one-line suite': 'if x: match a, (b',
    # A call left open in a later operand.
    'a call left open': 'x = 1; foo a, b (',
    'a starred call left open': 'x = 1; foo a, *b (',
    'a bracket and nothing in it': 'x = 1; foo a, (',
    'a call left open in a one-line suite': 'if x: foo a, b (',
    'match after a semicolon, a call left open': 'x = 1; match a, b (',
    # A name followed by more operands inside an operand.
    'a call left open after a second name': 'foo a, b c (d',
    'a second name before the comma': 'foo a b, (c',
    'a third name before the comma': 'foo a b c, (d',
    'a second name in the second operand': 'foo a, b c, (d',
    # These already agreed.
    'a bracket right after the operand': 'foo a (b',
    'a parenthesized first operand': 'foo (a), (b',
    'a closed bracket': 'foo a, (b)',
    'two commas': 'foo a,, (b',
    'an attribute before the operand': 'foo.x a, (b',
    'in a call': 'f(foo a, (b',
    'a match line': 'match a, (b',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    'a bracket in the second operand': ('SyntaxError', "'(' was never closed", 1, 8, 1, 0),
    'after a semicolon': ('SyntaxError', "'(' was never closed", 1, 15, 1, 0),
    'in a one-line suite': ('SyntaxError', "'(' was never closed", 1, 14, 1, 0),
    'after an assignment': ('SyntaxError', "'(' was never closed", 1, 12, 1, 0),
    'in a function': ('SyntaxError', "'(' was never closed", 2, 12, 2, 0),
    'after return': ('SyntaxError', "'(' was never closed", 2, 19, 2, 0),
    'a list in the third operand': ('SyntaxError', "'[' was never closed", 1, 11, 1, 0),
    'a set display': ('SyntaxError', "'{' was never closed", 1, 8, 1, 0),
    'after a starred operand': ('SyntaxError', "'(' was never closed", 1, 12, 1, 0),
    'a later line inside the bracket': ('SyntaxError', "'(' was never closed", 1, 8, 1, 0),
    'print': ('SyntaxError', "'(' was never closed", 1, 10, 1, 0),
    'match after a semicolon': ('SyntaxError', "'(' was never closed", 1, 17, 1, 0),
    'match in a one-line suite': ('SyntaxError', "'(' was never closed", 1, 16, 1, 0),
    'a call left open': ('SyntaxError', "'(' was never closed", 1, 17, 1, 0),
    'a starred call left open': ('SyntaxError', "'(' was never closed", 1, 18, 1, 0),
    'a bracket and nothing in it': ('SyntaxError', "'(' was never closed", 1, 15, 1, 0),
    'a call left open in a one-line suite': ('SyntaxError', "'(' was never closed", 1, 16, 1, 0),
    'match after a semicolon, a call left open': ('SyntaxError', "'(' was never closed", 1, 19, 1, 0),
    'a call left open after a second name': ('SyntaxError', "'(' was never closed", 1, 12, 1, 0),
    'a second name before the comma': ('SyntaxError', "'(' was never closed", 1, 10, 1, 0),
    'a third name before the comma': ('SyntaxError', "'(' was never closed", 1, 12, 1, 0),
    'a second name in the second operand': ('SyntaxError', "'(' was never closed", 1, 13, 1, 0),
    'a bracket right after the operand': ('SyntaxError', "'(' was never closed", 1, 7, 1, 0),
    'a parenthesized first operand': ('SyntaxError', "'(' was never closed", 1, 10, 1, 0),
    'a closed bracket': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'two commas': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'an attribute before the operand': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'in a call': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 8),
    'a match line': ('SyntaxError', "'(' was never closed", 1, 10, 1, 0),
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
