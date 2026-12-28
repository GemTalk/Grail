"""A star pattern stands only as an element of a sequence pattern.

CPython's grammar (Grammar/python.gram, 3.14):

    open_sequence_pattern:  maybe_star_pattern ',' maybe_sequence_pattern?
    maybe_sequence_pattern: ','.maybe_star_pattern+ ','?
    maybe_star_pattern:     star_pattern | pattern

Nothing else names star_pattern, and pattern never reaches it.  So a ``*``
can start a pattern only inside ``[...]``, inside a parenthesized sequence
``(..., ...)``, or as an element of an open sequence (``case a, *b:``).
Grail parsed a star pattern wherever a pattern could stand (#3383):

- **In a class or mapping pattern,** or as an alternative, ``case e(*y):``,
  ``case {1: *y}:`` and ``case [1 | *y]:`` compiled.  CPython has plain
  invalid syntax at the star.
- **On its own,** ``case *y:`` compiled.  CPython's open sequence needs a
  comma after the star pattern, so the error is at the token after it, the
  colon; ``case *y as z:`` fails at the ``as``.
- **With an as or an alternative,** ``case [*y as z]:`` compiled, and
  ``case *y | 1:`` was "alternative patterns bind different names".
  star_pattern is a whole element: what follows it must be a comma or the
  closing bracket.

The controls keep what already agreed: a star in a list, in a
parenthesized sequence and in an open sequence, a mapping's rest, a double
star anywhere else, the multiple-star error, and a star pattern followed by
a name, an equals or a dot, which failed at that token already.

A star pattern in a list left open is the same error, not the bracket:
``case [*y | 1:`` fails at the bar.  That needed the bracket rule to leave
case patterns alone too (#3342).

A star before anything but a name (``case [*1]:``) is case_as_target.py's
(#3385), and a trailing comma at the end of the line is
case_trailing_comma.py's (#3403).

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


def case(pattern, tail=':\n  pass\n'):
    return 'match x:\n case ' + pattern + tail


GUARD = ' if g:\n  pass\n'

CASES = {
    # A star where no sequence element stands: invalid syntax at the star.
    'a star in a class pattern': case('e(*y)'),
    'a star after a positional in a class pattern': case('e(y, *z)'),
    'a star as a keyword pattern': case('e(a=*y)'),
    'a star after a keyword pattern': case('e(a=1, *y)'),
    'a star before a keyword pattern': case('e(*y, a=1)'),
    'a star in a dotted class pattern': case('e.f(*y)'),
    'a star as a mapping value': case('{1: *y}'),
    'a star in a class pattern in a list': case('[e(*y)]'),
    'a star in a class pattern in a mapping': case('{1: e(*y)}'),
    'a star as an alternative in a list': case('[1 | *y]'),
    'a star as an alternative': case('1 | *y'),
    'a star as an alternative before a comma': case('1 | *y,'),
    'a star in a class pattern with a guard': case('e(*y)', GUARD),
    'a star in a class pattern left open': case('e(*y', '\n'),

    # A star with no comma after it: invalid syntax at the next token.
    'a star alone': case('*y'),
    'a star wildcard alone': case('*_'),
    'a star alone with a guard': case('*y', GUARD),
    'a star alone at the end of the line': case('*y', '\n'),
    'a star then as': case('*y as z'),
    'a star then as in a list': case('[*y as z]'),
    'a star then as in a parenthesized sequence': case('(*y as z,)'),
    'a star then as after a comma': case('1, *y as z'),
    'a star then as with a guard': case('*y as z', GUARD),
    'a star then an alternative': case('*y | 1'),
    'a star then an alternative in a list': case('[*y | 1]'),
    'a star then an alternative in a parenthesized sequence': case('(*y | 1,)'),
    'a star then an alternative after a comma': case('1, *y | 2'),
    'a star then an alternative with a guard': case('*y | 1', GUARD),
    'a star then an alternative in a list left open': case('[*y | 1'),
    'a star then an alternative in a list left open at the end of the line': case('[*y | 1', '\n'),
    'a star then a guard in a list left open': case('[*y if 1', '\n'),

    # Controls: these agreed before.
    'a star in a list': case('[*y]'),
    'a star wildcard in a list': case('[*_]'),
    'a star in a parenthesized sequence': case('(*y,)'),
    'a star first in a parenthesized sequence': case('(*y, 1)'),
    'a star in an open sequence': case('*y,'),
    'a star after a comma': case('1, *y'),
    'a star in an open sequence with a guard': case('1, *y', GUARD),
    'a star then a capture with as': case('*y, 1 as z'),
    'a mapping rest': case('{**y}'),
    'a double star as a mapping value': case('{1: **y}'),
    'a double star in a class pattern': case('e(**y)'),
    'a double star alone': case('**y'),
    'a star in a group': case('(*y)'),
    'two stars in an open sequence': case('*y, *z'),
    'two stars in a list': case('[*y, *z]'),
    'a star then a name': case('*y z'),
    'a star then an equals': case('*y = 1'),
    'a star then an attribute': case('*y.z'),
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}


def unpack(value):
    match value:
        case [1, *rest]:
            return ('list', rest)
        case (2, *rest, 9):
            return ('middle', rest)
        case 3, *_:
            return ('open', None)
        case {'k': [*inner]}:
            return ('nested', inner)
    return 'other'


RESULTS['star patterns bind at run time'] = [
    unpack([1, 2, 3]), unpack((2, 5, 6, 9)), unpack([3, 4]), unpack({'k': (7, 8)}),
    unpack([4]),
]


EXPECTED = {
    'a star in a class pattern': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a star after a positional in a class pattern': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a star as a keyword pattern': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'a star after a keyword pattern': ('SyntaxError', 'invalid syntax', 2, 14, 2, 15),
    'a star before a keyword pattern': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a star in a dotted class pattern': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'a star as a mapping value': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'a star in a class pattern in a list': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a star in a class pattern in a mapping': ('SyntaxError', 'invalid syntax', 2, 13, 2, 14),
    'a star as an alternative in a list': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a star as an alternative': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'a star as an alternative before a comma': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'a star in a class pattern with a guard': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a star in a class pattern left open': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a star alone': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a star wildcard alone': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a star alone with a guard': ('SyntaxError', 'invalid syntax', 2, 10, 2, 12),
    'a star alone at the end of the line': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a star then as': ('SyntaxError', 'invalid syntax', 2, 10, 2, 12),
    'a star then as in a list': ('SyntaxError', 'invalid syntax', 2, 11, 2, 13),
    'a star then as in a parenthesized sequence': ('SyntaxError', 'invalid syntax', 2, 11, 2, 13),
    'a star then as after a comma': ('SyntaxError', 'invalid syntax', 2, 13, 2, 15),
    'a star then as with a guard': ('SyntaxError', 'invalid syntax', 2, 10, 2, 12),
    'a star then an alternative': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a star then an alternative in a list': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'a star then an alternative in a parenthesized sequence': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'a star then an alternative after a comma': ('SyntaxError', 'invalid syntax', 2, 13, 2, 14),
    'a star then an alternative with a guard': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a star then an alternative in a list left open': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'a star then an alternative in a list left open at the end of the line': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'a star then a guard in a list left open': ('SyntaxError', 'invalid syntax', 2, 11, 2, 13),
    'a star in a list': 'compiled',
    'a star wildcard in a list': 'compiled',
    'a star in a parenthesized sequence': 'compiled',
    'a star first in a parenthesized sequence': 'compiled',
    'a star in an open sequence': 'compiled',
    'a star after a comma': 'compiled',
    'a star in an open sequence with a guard': 'compiled',
    'a star then a capture with as': 'compiled',
    'a mapping rest': 'compiled',
    'a double star as a mapping value': ('SyntaxError', 'invalid syntax', 2, 11, 2, 13),
    'a double star in a class pattern': ('SyntaxError', 'invalid syntax', 2, 9, 2, 11),
    'a double star alone': ('SyntaxError', 'invalid syntax', 2, 7, 2, 9),
    'a star in a group': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'two stars in an open sequence': ('SyntaxError', 'multiple starred names in sequence pattern', 2, 7, 2, 13),
    'two stars in a list': ('SyntaxError', 'multiple starred names in sequence pattern', 2, 7, 2, 15),
    'a star then a name': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a star then an equals': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a star then an attribute': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'star patterns bind at run time': [('list', [2, 3]), ('middle', [5, 6]), ('open', None), ('nested', [7, 8]), 'other'],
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
