"""What follows ``as`` in a case pattern is CPython's target or its error.

CPython's grammar (Grammar/python.gram, 3.14):

    as_pattern:             or_pattern 'as' pattern_capture_target
                          | invalid_as_pattern
    pattern_capture_target: !"_" NAME !('.' | '(' | '=')
    invalid_as_pattern:     or_pattern 'as' "_"          (cannot use '_' as a target)
                          | or_pattern 'as' expression   (cannot use %s as pattern target)

Grail decided by a lookahead of its own, a following ``.``, ``(`` or ``[``,
and dropped an expression whose parse failed (#3385):

- **The lookahead.**  ``case y as z[1]:`` binds the z and then fails at the
  ``[``, where Grail named the subscript; ``case y as z = 1:`` names the z,
  where Grail bound it and failed at the ``=``.
- **The longest prefix.**  invalid_as_pattern's expression is the longest
  prefix that parses: ``case y as z (:`` names the z, and ``case y as z.w if
  g:``, whose conditional has no ``else``, the z.w.  Grail's parse of the
  whole failed, it took the z as the target, and the error came later, or
  was the bracket.
- **No expression.**  After ``as``, a ``*``, a statement keyword or the
  colon is plain invalid syntax at that token.  Grail said "expected a name
  to bind", which CPython never says, and so did a star or a double star
  before anything but a name (``case [*1]:``).
- **The missing comma.**  The expression's parse tries invalid_expression
  first, so inside brackets ``case [y as z.w w]:`` is "Perhaps you forgot a
  comma?".

The controls keep what already agreed: a plain capture, ``_``, an attribute,
a call, a literal and a group.

Not covered, because they are wrong for other reasons: ``pass if a else b``
where a bracket is left open (#3395); the missing comma where the second
expression is a call left open (#3217); a ``:=`` after the expression, with a
bracket left open, and an ``if`` after a capture in a sequence left open
(#3342).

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
    return 'match y:\n case ' + pattern + tail


BODY = ':\n  pass\n'

CASES = {
    # pattern_capture_target's lookahead: a '[' does not refuse a name, an '=' does.
    'a subscripted target binds and fails at the bracket': case('y as z[1]', BODY),
    'a target left subscripted at the end of the input': case('y as z['),
    'a target before an equals is named': case('y as z = 1', BODY),
    'a target before an equals with no spaces': case('y as z=1', BODY),
    'a target before an equals in a sequence': case('[y as z = 1]', BODY),
    'a target before an equals in a class pattern': case('e(y as z = 1)', BODY),
    'a target before an equals at the end of the input': case('y as z ='),
    'a target before a comparison binds': case('y as z == 1', BODY),
    'a target before a plus binds': case('y as z + (', BODY),

    # invalid_as_pattern's expression is the longest prefix that parses.
    'a call left open names the name': case('y as z (', BODY),
    'an attribute then a call left open': case('y as z.w (', BODY),
    'a call then a call left open': case('y as z(1) (', BODY),
    'a call left open with an argument': case('y as z ( w', BODY),
    'a call left open in a sequence': case('[y as z (', BODY),
    'a call left open in a class pattern': case('e(y as z (', BODY),
    'a conditional without else before the colon': case('y as z.w if g', BODY),
    'a literal conditional without else': case('y as 1 if g', BODY),
    'a call before a guard': case('y as z(1) if g', BODY),
    'a dot at the end': case('y as z.', BODY),
    'a dot at the end of the input': case('y as z.'),
    'a call at the end of the input': case('y as z(', BODY),
    'a call left open at the end of the input is the bracket': case('y as z ('),

    # Where no expression starts, plain invalid syntax at that token.
    'a star target': case('y as *z', BODY),
    'a double star target': case('y as **z', BODY),
    'pass as the target': case('y as pass', BODY),
    'continue as the target': case('y as continue', BODY),
    'return as the target': case('y as return', BODY),
    'yield as the target': case('y as yield z', BODY),
    'no target before the colon': case('y as', BODY),
    'pass then a bracket left open': case('y as pass (', BODY),
    'pass then a bracket at the end of the input': case('y as pass ('),
    'a star target in a sequence': case('[y as *z]', BODY),
    'pass in a sequence left open': case('[y as pass', BODY),
    'pass if else names the statement': case('y as pass if w else v', BODY),

    # The same message reached through a star or a double star.
    'a literal after a star': case('[*1]', BODY),
    'pass after a double star': case('{**pass}', BODY),
    'a literal after a double star after an item': case('{1: z, **1}', BODY),

    # invalid_expression's missing comma, tried first inside brackets.
    'an attribute then a name in a sequence': case('[y as z.w w]', BODY),
    'an attribute then a list in a sequence': case('[y as z.w []]', BODY),
    'an attribute then a string in a sequence': case("[y as z.w 'a']", BODY),
    'a call then a name in a sequence': case('[y as z(1) w]', BODY),
    'two literals in a sequence': case('[y as 1 2]', BODY),
    'an attribute then a name in a class pattern': case('e(y as z.w w)', BODY),
    'an attribute then a name with no bracket': case('y as z.w w', BODY),

    # Controls: these agreed before.
    'a capture compiles': case('y as z', BODY),
    'an underscore cannot be a target': case('y as _', BODY),
    'an underscore before a call': case('y as _ (', BODY),
    'an attribute is named': case('y as z.w', BODY),
    'a call is named': case('y as z(1)', BODY),
    'a literal is named': case('y as 1', BODY),
    'a group is named': case('y as (z)', BODY),
    'a list is named': case('y as [z]', BODY),
    'an alternative after the target': case('y as z | w', BODY),
    'a second as': case('y as z as w', BODY),
    'None is named': case('y as None', BODY),
    'a target then a guard with else': case('y as z if w else v', BODY),
    'an attribute in a guard is a guard': case('y as z if w.v', BODY),
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}


def bind(value):
    match value:
        case [1, (2 | 3) as z]:
            return ('alternative', z)
        case {1: (int() as z)}:
            return ('mapping', z)
        case str() as z if z:
            return ('guarded', z)
        case (4 as z) | (5 as z):
            return ('either', z)
    return 'other'


RESULTS['as patterns bind at run time'] = [
    bind([1, 3]), bind({1: 7}), bind('s'), bind(''), bind(5), bind([1, 4]),
]

EXPECTED = {
    'a subscripted target binds and fails at the bracket': ('SyntaxError', 'invalid syntax', 2, 13, 2, 14),
    'a target left subscripted at the end of the input': ('SyntaxError', 'invalid syntax', 2, 13, 2, 14),
    'a target before an equals is named': ('SyntaxError', 'cannot use name as pattern target', 2, 12, 2, 13),
    'a target before an equals with no spaces': ('SyntaxError', 'cannot use name as pattern target', 2, 12, 2, 13),
    'a target before an equals in a sequence': ('SyntaxError', 'cannot use name as pattern target', 2, 13, 2, 14),
    'a target before an equals in a class pattern': ('SyntaxError', 'cannot use name as pattern target', 2, 14, 2, 15),
    'a target before an equals at the end of the input': ('SyntaxError', 'cannot use name as pattern target', 2, 12, 2, 13),
    'a target before a comparison binds': ('SyntaxError', 'invalid syntax', 2, 14, 2, 16),
    'a target before a plus binds': ('SyntaxError', 'invalid syntax', 2, 14, 2, 15),
    'a call left open names the name': ('SyntaxError', 'cannot use name as pattern target', 2, 12, 2, 13),
    'an attribute then a call left open': ('SyntaxError', 'cannot use attribute as pattern target', 2, 12, 2, 15),
    'a call then a call left open': ('SyntaxError', 'cannot use function call as pattern target', 2, 12, 2, 16),
    'a call left open with an argument': ('SyntaxError', 'cannot use name as pattern target', 2, 12, 2, 13),
    'a call left open in a sequence': ('SyntaxError', 'cannot use name as pattern target', 2, 13, 2, 14),
    'a call left open in a class pattern': ('SyntaxError', 'cannot use name as pattern target', 2, 14, 2, 15),
    'a conditional without else before the colon': ('SyntaxError', 'cannot use attribute as pattern target', 2, 12, 2, 15),
    'a literal conditional without else': ('SyntaxError', 'cannot use literal as pattern target', 2, 12, 2, 13),
    'a call before a guard': ('SyntaxError', 'cannot use function call as pattern target', 2, 12, 2, 16),
    'a dot at the end': ('SyntaxError', 'cannot use name as pattern target', 2, 12, 2, 13),
    'a dot at the end of the input': ('SyntaxError', 'cannot use name as pattern target', 2, 12, 2, 13),
    'a call at the end of the input': ('SyntaxError', 'cannot use name as pattern target', 2, 12, 2, 13),
    'a call left open at the end of the input is the bracket': ('SyntaxError', "'(' was never closed", 2, 14, 2, 0),
    'a star target': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a double star target': ('SyntaxError', 'invalid syntax', 2, 12, 2, 14),
    'pass as the target': ('SyntaxError', 'invalid syntax', 2, 12, 2, 16),
    'continue as the target': ('SyntaxError', 'invalid syntax', 2, 12, 2, 20),
    'return as the target': ('SyntaxError', 'invalid syntax', 2, 12, 2, 18),
    'yield as the target': ('SyntaxError', 'invalid syntax', 2, 12, 2, 17),
    'no target before the colon': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'pass then a bracket left open': ('SyntaxError', 'invalid syntax', 2, 12, 2, 16),
    'pass then a bracket at the end of the input': ('SyntaxError', 'invalid syntax', 2, 12, 2, 16),
    'a star target in a sequence': ('SyntaxError', 'invalid syntax', 2, 13, 2, 14),
    'pass in a sequence left open': ('SyntaxError', 'invalid syntax', 2, 13, 2, 17),
    'pass if else names the statement': ('SyntaxError', "expected expression before 'if', but statement is given", 2, 12, 2, 16),
    'a literal after a star': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'pass after a double star': ('SyntaxError', 'invalid syntax', 2, 10, 2, 14),
    'a literal after a double star after an item': ('SyntaxError', 'invalid syntax', 2, 16, 2, 17),
    'an attribute then a name in a sequence': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 2, 13, 2, 18),
    'an attribute then a list in a sequence': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 2, 13, 2, 19),
    'an attribute then a string in a sequence': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 2, 13, 2, 20),
    'a call then a name in a sequence': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 2, 13, 2, 19),
    'two literals in a sequence': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 2, 13, 2, 16),
    'an attribute then a name in a class pattern': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 2, 14, 2, 19),
    'an attribute then a name with no bracket': ('SyntaxError', 'cannot use attribute as pattern target', 2, 12, 2, 15),
    'a capture compiles': 'compiled',
    'an underscore cannot be a target': ('SyntaxError', "cannot use '_' as a target", 2, 12, 2, 13),
    'an underscore before a call': ('SyntaxError', "cannot use '_' as a target", 2, 12, 2, 13),
    'an attribute is named': ('SyntaxError', 'cannot use attribute as pattern target', 2, 12, 2, 15),
    'a call is named': ('SyntaxError', 'cannot use function call as pattern target', 2, 12, 2, 16),
    'a literal is named': ('SyntaxError', 'cannot use literal as pattern target', 2, 12, 2, 13),
    'a group is named': ('SyntaxError', 'cannot use name as pattern target', 2, 13, 2, 14),
    'a list is named': ('SyntaxError', 'cannot use list as pattern target', 2, 12, 2, 15),
    'an alternative after the target': ('SyntaxError', 'invalid syntax', 2, 14, 2, 15),
    'a second as': ('SyntaxError', 'invalid syntax', 2, 14, 2, 16),
    'None is named': ('SyntaxError', 'cannot use None as pattern target', 2, 12, 2, 16),
    'a target then a guard with else': ('SyntaxError', 'invalid syntax', 2, 19, 2, 23),
    'an attribute in a guard is a guard': 'compiled',
    'as patterns bind at run time': [('alternative', 3), ('mapping', 7), ('guarded', 's'), 'other', ('either', 5), 'other'],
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
