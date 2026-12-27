"""In a case pattern, ``_`` is always the whole wildcard.

CPython's grammar (Grammar/python.gram, 3.14):

    closed_pattern:
        | literal_pattern
        | capture_pattern
        | wildcard_pattern
        | value_pattern
        | group_pattern
        | sequence_pattern
        | mapping_pattern
        | class_pattern
    wildcard_pattern: "_"

wildcard_pattern comes before value_pattern and class_pattern, and an
ordered choice never goes back to an alternative after one has succeeded.
So whatever follows the ``_`` has to be what follows a pattern.  Grail read
``_`` followed by ``.`` or ``(`` as the head of a value or class pattern,
so ``case _.y:``, ``case _():`` and ``case _ (1):`` compiled, where CPython
has plain invalid syntax at the token after the ``_`` (#3415).  With the
bracket left open, the error was the bracket.

A mapping key is different: key_value_pattern takes attr directly, so
``case {_.z: 1}:`` compiles in both, as one control checks.  The other
controls keep what already agreed: the wildcard alone, in a list, with as
and as an alternative; names that are not ``_`` (``a.y``, ``a()``,
``__.y``, ``_a()``); and ``_`` followed by a name, an equals or a square
bracket.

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


CASES = {
    # _ then a dot or a bracket: invalid syntax at the token after the _.
    'a wildcard then an attribute': case('_.y'),
    'a wildcard then a dot': case('_.'),
    'a wildcard then a deeper attribute': case('_.y.z'),
    'a wildcard then a call': case('_()'),
    'a wildcard then a call with a pattern': case('_(1)'),
    'a wildcard then a keyword pattern': case('_(a=1)'),
    'a wildcard then a space and a call': case('_ (1)'),
    'a wildcard then an attribute and a call': case('_.y()'),
    'a wildcard then an attribute in a list': case('[_.y]'),
    'a wildcard then a call in a class pattern': case('e(_())'),
    'a wildcard then an attribute as a keyword pattern': case('e(k=_.y)'),
    'a wildcard then an attribute as a mapping value': case('{1: _.y}'),
    'a wildcard then an attribute as an alternative': case('1 | _.y'),
    'a wildcard then an attribute and no colon': case('_.y', '\n'),
    'a wildcard then a bracket left open': case('_ (', '\n'),
    'a wildcard in a list then a bracket left open': case('[_ (', '\n'),
    'a wildcard in a class pattern then a bracket left open': case('e(_ (', '\n'),

    # Controls.
    'a wildcard': case('_'),
    'a wildcard in a list': case('[_]'),
    'a wildcard with as': case('_ as z'),
    'a wildcard as an alternative': case('1 | _'),
    'a mapping key on the wildcard name': case('{_.z: 1}'),
    'a name then an attribute': case('a.y'),
    'a name then a call': case('a()'),
    'a double underscore then an attribute': case('__.y'),
    'an underscored name then a call': case('_a()'),
    'a wildcard then a name': case('_ y'),
    'a wildcard then an equals': case('_ =', '\n'),
    'a wildcard then a square bracket left open': case('_ [', '\n'),
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}


class P:
    y = 5


def classify(value):
    match value:
        case P.y:
            return 'five'
        case [_, _]:
            return 'pair'
        case {'k': _}:
            return 'keyed'
        case _:
            return 'other'


RESULTS['the wildcard matches at run time'] = [
    classify(5), classify([1, 2]), classify({'k': 3}), classify('s'),
]


EXPECTED = {
    'a wildcard then an attribute': ('SyntaxError', 'invalid syntax', 2, 8, 2, 9),
    'a wildcard then a dot': ('SyntaxError', 'invalid syntax', 2, 8, 2, 9),
    'a wildcard then a deeper attribute': ('SyntaxError', 'invalid syntax', 2, 8, 2, 9),
    'a wildcard then a call': ('SyntaxError', 'invalid syntax', 2, 8, 2, 9),
    'a wildcard then a call with a pattern': ('SyntaxError', 'invalid syntax', 2, 8, 2, 9),
    'a wildcard then a keyword pattern': ('SyntaxError', 'invalid syntax', 2, 8, 2, 9),
    'a wildcard then a space and a call': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a wildcard then an attribute and a call': ('SyntaxError', 'invalid syntax', 2, 8, 2, 9),
    'a wildcard then an attribute in a list': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a wildcard then a call in a class pattern': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a wildcard then an attribute as a keyword pattern': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a wildcard then an attribute as a mapping value': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a wildcard then an attribute as an alternative': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a wildcard then an attribute and no colon': ('SyntaxError', 'invalid syntax', 2, 8, 2, 9),
    'a wildcard then a bracket left open': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a wildcard in a list then a bracket left open': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a wildcard in a class pattern then a bracket left open': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'a wildcard': 'compiled',
    'a wildcard in a list': 'compiled',
    'a wildcard with as': 'compiled',
    'a wildcard as an alternative': 'compiled',
    'a mapping key on the wildcard name': 'compiled',
    'a name then an attribute': 'compiled',
    'a name then a call': 'compiled',
    'a double underscore then an attribute': 'compiled',
    'an underscored name then a call': 'compiled',
    'a wildcard then a name': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a wildcard then an equals': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a wildcard then a square bracket left open': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'the wildcard matches at run time': ['five', 'pair', 'keyed', 'other'],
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
