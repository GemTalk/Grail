"""Where an error lands in source that has ``..=`` in it.

Python has no ``..=`` operator.  CPython's lexer reads ``.``, ``.`` and
``=`` as three tokens (``...`` is the only operator of three dots), so an
error there is placed on the token where the parse fails: the second dot
in ``x = b..=1``, the ``=`` in ``from ..= import x``.

Grail's tokenizer took ``..=`` as one operator, by the same three-character
rule that makes ``**=``, ``//=``, ``<<=`` and ``>>=``, so its errors covered
all three characters from the first dot (#3519).

``f(b.....=1)`` is in missing_comma_operand_prefix.py: CPython reads it as
``b ...`` followed by dots, which is the missing comma over the two (#3217).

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
    # ``..=`` is a dot, a dot and an ``=``.
    'after a name in an assignment': 'x = b..=1',
    'in a call': 'f(b..=1)',
    'as a keyword argument': 'f(k..=1)',
    'after a later argument': 'f(b, c..=1)',
    'after a star in a call': 'f(*b..=1)',
    'at the start of a value': 'x = ..=1',
    'in a relative import': 'from ..= import x',
    'as a statement': 'b..=1',
    'at the end of a statement': 'b..=',
    'spaced out from its operands': 'x = b ..= 1',
    'in a list': '[b..=1]',
    'in a subscript': 'a[b..=1]',
    'in a lambda': 'lambda: b..=1',
    'in a del': 'del b..=1',
    'in an annotation': 'x: b..=1',
    'after a semicolon': 'x = 1; b..=1',
    'in a block': 'if x:\n    b..=1',
    'in an f-string': 'f"{b..=1}"',
    'followed by more dots': 'x = b..=..1',
    'twice equal': 'x = b..==1',
    # These already agreed: the tokens around them are not ``..=``.
    'an ellipsis then equals': 'x = b...=1',
    'an ellipsis then equals in an import': 'from ...= import x',
    'one dot then equals': 'x = b.=1',
    'a dot, a space, then dot equals': 'x = b. .=1',
    'two dots, a space, then equals': 'x = b.. =1',
    'four dots then equals': 'x = b....=1',
    'two dots in a relative import': 'from .. import x',
    'two dots before a name in an import': 'from ..a import x',
    'augmented assignments still one token': 'x **= 2; x //= 2; x <<= 1; x >>= 1',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    'after a name in an assignment': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'in a call': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'as a keyword argument': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'after a later argument': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'after a star in a call': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'at the start of a value': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'in a relative import': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'as a statement': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    'at the end of a statement': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    'spaced out from its operands': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'in a list': ('SyntaxError', 'invalid syntax', 1, 4, 1, 5),
    'in a subscript': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'in a lambda': ('SyntaxError', 'invalid syntax', 1, 11, 1, 12),
    'in a del': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'in an annotation': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'after a semicolon': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'in a block': ('SyntaxError', 'invalid syntax', 2, 7, 2, 8),
    'in an f-string': ('SyntaxError', "f-string: expecting '=', or '!', or ':', or '}'", 1, 5, 1, 6),
    'followed by more dots': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'twice equal': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'an ellipsis then equals': ('SyntaxError', 'invalid syntax', 1, 6, 1, 9),
    'an ellipsis then equals in an import': ('SyntaxError', 'invalid syntax', 1, 9, 1, 10),
    'one dot then equals': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a dot, a space, then dot equals': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'two dots, a space, then equals': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'four dots then equals': ('SyntaxError', 'invalid syntax', 1, 6, 1, 9),
    'two dots in a relative import': 'compiled',
    'two dots before a name in an import': 'compiled',
    'augmented assignments still one token': 'compiled',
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
