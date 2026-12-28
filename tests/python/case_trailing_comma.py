"""A case pattern ending in a trailing comma, then the end of the line.

CPython's grammar (Grammar/python.gram, 3.14):

    case_block:             invalid_case_block | "case" patterns guard? ':' block
    invalid_case_block:     "case" patterns guard? NEWLINE   -> "expected ':'"
    open_sequence_pattern:  maybe_star_pattern ',' maybe_sequence_pattern?
    maybe_sequence_pattern: ','.maybe_star_pattern+ ','?

So ``1,`` is a whole open sequence, and a NEWLINE after it is
invalid_case_block's: "expected ':'" at the newline, as for any other
pattern with no colon.  Grail ended the sequence at a trailing comma only
before a colon or an ``if``.  Before the end of the line it parsed another
element, which failed there as plain invalid syntax (#3403).

The controls keep what already agreed: a pattern with no comma and no
colon, a trailing comma before a guard or a colon, and a trailing comma
before a token no pattern starts with, which is plain invalid syntax (or
the tokenizer's error) at that token.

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


def case(pattern, tail='\n'):
    return 'match x:\n case ' + pattern + tail


BODY = ':\n  pass\n'

CASES = {
    # A trailing comma, then the end of the line: "expected ':'".
    'a literal then a comma': case('1,'),
    'two literals then a comma': case('1, 2,'),
    'a star then a comma': case('*y,'),
    'a literal and a star then a comma': case('1, *y,'),
    'a capture then a comma': case('a,'),
    'a wildcard then a comma': case('_,'),
    'a list then a comma': case('[1],'),
    'a class pattern then a comma': case('e(),'),
    'a value pattern then a comma': case('a.b,'),
    'a mapping then a comma': case('{1: 2},'),
    'an alternative then a comma': case('a | b,'),
    'an as pattern then a comma': case('a as b,'),
    'a comma at the end of the input': case('1,', ''),
    'a comma then a comment': case('1,', ' # c\n'),
    'a comma then a body on the next line': case('1,', '\n  pass\n'),
    'a comma in a later case': 'match x:\n case 1:\n  pass\n case 2,\n',
    'a comma in a nested match': 'match x:\n case 1:\n  match y:\n   case 2,\n',

    # Controls.
    'no comma': case('1'),
    'two literals and no comma': case('1, 2'),
    'a comma then a guard': case('1, if g'),
    'a comma then a guard and a colon': case('1, if g', BODY),
    'a comma then a colon': case('1,', BODY),
    'a star then a comma and a colon': case('*y,', BODY),
    'a comma then as': case('1, as z', BODY),
    'a comma then a closing bracket': case('1, )'),
    'a comma then an equals': case('1, ='),
    'a comma then a bar': case('1, | 2', BODY),
    'two commas': case('1,,', BODY),
    'a comma then a bracket left open': case('1, ('),
    'a comma then a keyword': case('1, pass'),
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}


def shape(value):
    match value:
        case 1, 2,:
            return 'pair'
        case *rest,:
            return ('star', rest)
    return 'other'


RESULTS['open sequences with a trailing comma match at run time'] = [
    shape((1, 2)), shape([3, 4, 5]), shape(()), shape(5), shape('ab'),
]


EXPECTED = {
    'a literal then a comma': ('SyntaxError', "expected ':'", 2, 9, 2, 10),
    'two literals then a comma': ('SyntaxError', "expected ':'", 2, 12, 2, 13),
    'a star then a comma': ('SyntaxError', "expected ':'", 2, 10, 2, 11),
    'a literal and a star then a comma': ('SyntaxError', "expected ':'", 2, 13, 2, 14),
    'a capture then a comma': ('SyntaxError', "expected ':'", 2, 9, 2, 10),
    'a wildcard then a comma': ('SyntaxError', "expected ':'", 2, 9, 2, 10),
    'a list then a comma': ('SyntaxError', "expected ':'", 2, 11, 2, 12),
    'a class pattern then a comma': ('SyntaxError', "expected ':'", 2, 11, 2, 12),
    'a value pattern then a comma': ('SyntaxError', "expected ':'", 2, 11, 2, 12),
    'a mapping then a comma': ('SyntaxError', "expected ':'", 2, 14, 2, 15),
    'an alternative then a comma': ('SyntaxError', "expected ':'", 2, 13, 2, 14),
    'an as pattern then a comma': ('SyntaxError', "expected ':'", 2, 14, 2, 15),
    'a comma at the end of the input': ('SyntaxError', "expected ':'", 2, 9, 2, 10),
    'a comma then a comment': ('SyntaxError', "expected ':'", 2, 10, 2, 14),
    'a comma then a body on the next line': ('SyntaxError', "expected ':'", 2, 9, 2, 10),
    'a comma in a later case': ('SyntaxError', "expected ':'", 4, 9, 4, 10),
    'a comma in a nested match': ('SyntaxError', "expected ':'", 4, 11, 4, 12),
    'no comma': ('SyntaxError', "expected ':'", 2, 8, 2, 9),
    'two literals and no comma': ('SyntaxError', "expected ':'", 2, 11, 2, 12),
    'a comma then a guard': ('SyntaxError', "expected ':'", 2, 14, 2, 15),
    'a comma then a guard and a colon': 'compiled',
    'a comma then a colon': 'compiled',
    'a star then a comma and a colon': 'compiled',
    'a comma then as': ('SyntaxError', 'invalid syntax', 2, 10, 2, 12),
    'a comma then a closing bracket': ('SyntaxError', "unmatched ')'", 2, 10, 2, 10),
    'a comma then an equals': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a comma then a bar': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'two commas': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a comma then a bracket left open': ('SyntaxError', "'(' was never closed", 2, 10, 2, 0),
    'a comma then a keyword': ('SyntaxError', 'invalid syntax', 2, 10, 2, 14),
    'open sequences with a trailing comma match at run time': ['pair', ('star', [3, 4, 5]), ('star', []), 'other', 'other'],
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
