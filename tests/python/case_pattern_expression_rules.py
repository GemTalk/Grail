"""No expression error rule applies inside a ``case`` pattern.

CPython parses a case's patterns as patterns in both passes of its parser,
never as an expression (Grammar/python.gram: case_block, patterns).  So none
of invalid_expression's rules, which explain an error in an expression, ever
reads them.  Grail applied three of those rules there:

- **A bracket after ``case``.**  Where a parse fails on the line of a bracket
  the source never closes, Grail asks whether one of CPython's error-pass
  rules would read on from the failure to the end of the input, which makes
  the error the bracket.  One such rule reads a subscript again as a list
  display.  Grail took the ``[`` of ``case [`` for a subscript, because the
  token before it is a NAME.  Reading it as a list (``[1 (`` a call), the
  parse reached the end, so ``case [1 (`` was "'[' was never closed" where
  CPython has invalid syntax at the ``(`` (#3342).
- **A statement keyword in a pattern.**  The rule for ``pass``, ``break``
  or ``continue`` where an expression is due reads on to the end.  Grail
  took a mapping pattern's value and a keyword pattern for places an
  expression is due, after their ``:`` and ``=``, so ``case {1: pass`` was
  the bracket.
- **A string in a pattern.**  invalid_expression's first alternative
  explains a string literal interrupted by an expression and another string
  ("invalid syntax. Is this intended to be part of the string?").  Grail
  applied it to a literal pattern, so ``case ['a' y 'b']:`` got that message
  where CPython has plain invalid syntax at the ``y``.  Its parse of what
  follows the string also read to the end, so ``case ['a' (`` was the
  bracket.

The controls keep the rules where an expression stands: ``case`` used as a
name, a guard, an ordinary statement, and what follows an ``as`` whose
target the parse refuses, which is invalid_as_pattern's expression, so that
``case [y as pass`` is the bracket in CPython too.

Not covered: a star pattern outside a sequence (#3383) and a bare name as a
mapping key (#3384), which are wrong for other reasons.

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
    # A bracket never closed after a pattern's own bracket: the error stands.
    'a literal then a bracket in a sequence': case('[1 ('),
    'a group then a bracket in a sequence': case('[(1) ('),
    'a sequence then a bracket in a sequence': case('[[1] ('),
    'a capture then a name in a sequence': case('[z w'),
    'a literal then a square bracket in a sequence': case('[1 ['),
    'a literal then a brace in a sequence': case('[1 {'),
    'a class pattern then a bracket in a sequence': case('[e(z) ('),
    'a mapping then a bracket in a sequence': case('[{1: z} ('),
    'a real part then a bracket in a sequence': case('[1 + 2 ('),
    'two imaginary parts then a bracket in a sequence': case('[1j + 2j ('),
    'a for in a sequence': case('[z for'),
    'a whole comprehension in a sequence': case('[z for w in v'),
    'a star then a for in a sequence': case('[*z for'),
    'an if in a sequence': case('[z if'),
    'a walrus in a sequence': case('[z := 1'),
    'an equals in a sequence': case('[z = 1'),
    'a lambda in a sequence': case('[z lambda'),
    'a star element then a bracket': case('[z, *w ('),
    'in a nested sequence': case('[[1 ('),
    'in a sequence after an element': case('[z, [1 ('),
    'in an alternative': case('[z | [1 ('),
    'in a group in a sequence': case('[(1 ('),
    "in a class pattern's sequence": case('e([1 ('),
    "in a keyword pattern's sequence": case('e(a=[1 ('),
    "in a mapping value's sequence": case('{1: [1 ('),
    'in a later case': 'match y:\n case z:\n  pass\n case [1 (\n',
    'in a nested match': 'match y:\n case [z]:\n  match w:\n   case [1 (\n',
    'with a colon after the bracket': case('[1 (', BODY),
    'a guard after a capture target in a sequence': case('[z as w if v'),
    'a guard with else after a capture target in a sequence': case('[z as w if v else u'),

    # A statement keyword where a pattern is due: no expression is due there.
    'pass as a mapping value': case('{1: pass'),
    'continue as a mapping value': case('{1: continue'),
    'pass as a keyword pattern': case('e(a=pass'),
    'pass in a sequence': case('[pass'),

    # A string in a pattern is a literal pattern, not an expression.
    'an interrupted string in a sequence': case("['a' z 'b']", BODY),
    'an interrupted string in a group': case("('a' z 'b')", BODY),
    'an interrupted string in a class pattern': case("e('a' z 'b')", BODY),
    'an interrupted string as a keyword pattern': case("e(a='a' z 'b')", BODY),
    'an interrupted string in a mapping value': case("{1: 'a' z 'b'}", BODY),
    'an interrupted string as a mapping key': case("{'a' z 'b': 1}", BODY),
    'an interrupted string as an alternative': case("[0 | 'a' z 'b']", BODY),
    'a string interrupted by a number': case("['a' 1 'b']", BODY),
    'a string interrupted by a subscript': case("['a' [1] 'b']", BODY),
    'a string interrupted by an attribute': case("['a' z.w 'b']", BODY),
    'adjacent strings interrupted': case("['a' 'b' z 'c']", BODY),
    'an interrupted string with its bracket open': case("['a' z 'b'"),
    'a string then a bracket in a sequence': case("['a' ("),
    'a string then a name then a bracket': case("['a' z ("),
    'a string then a bracket in a mapping': case("{'a' ("),
    'a string then a bracket in a class pattern': case("e('a' ("),

    # Controls: where an expression stands, the rules apply.
    'case as a name, subscripted': 'case[1 (\n',
    'case as a name in a case body': 'match y:\n case z:\n  case[1 (\n',
    'match as a name, subscripted': 'match[1 (\n',
    'a subscript in a guard': case('z if w[1 ('),
    'an interrupted string in a guard': case("z if ('a' w 'b')", BODY),
    'an interrupted string in a list': "x = ['a' z 'b']\n",
    'an interrupted string in a call': "f('a' z 'b')\n",
    'pass as a dict value': 'x = {1: pass\n',
    'pass as a keyword argument': 'f(a=pass\n',
    'pass as a target in a sequence': case('[z as pass'),
    'pass after an attribute target and a guard in a sequence': case('[z as w.v if v else pass'),
    'a bracket a pattern reads to the end': case('[1, ('),
    'a dotted class pattern left open in a sequence': case('[z.w ('),
    'a class pattern left open as a second element': case('[z, w ('),
    'a bracket at the start of a pattern': case('[('),
    'a missing colon after a sequence': case('[1] z'),
    'nested sequences compile': case('[1, (2, 3), [z, *w], {1: [v]}, e([u])]', BODY),
    'strings in patterns compile': case("['a' 'b', e(a='c'), {'d': 'e'}]", BODY),
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}


def kind(value):
    match value:
        case [1, (2, 3), [a, *b]]:
            return ('nested', a, b)
        case ['a' 'b', *rest]:
            return ('strings', rest)
        case [[x]]:
            return ('inner', x)
    return 'other'


RESULTS['the sequence patterns match at run time'] = [
    kind([1, (2, 3), [4, 5, 6]]), kind(['ab', 1, 2]), kind([[7]]), kind([1, 2]),
]

EXPECTED = {
    'a literal then a bracket in a sequence': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a group then a bracket in a sequence': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a sequence then a bracket in a sequence': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a capture then a name in a sequence': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a literal then a square bracket in a sequence': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a literal then a brace in a sequence': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a class pattern then a bracket in a sequence': ('SyntaxError', 'invalid syntax', 2, 13, 2, 14),
    'a mapping then a bracket in a sequence': ('SyntaxError', 'invalid syntax', 2, 15, 2, 16),
    'a real part then a bracket in a sequence': ('SyntaxError', 'imaginary number required in complex literal', 2, 12, 2, 13),
    'two imaginary parts then a bracket in a sequence': ('SyntaxError', 'real number required in complex literal', 2, 8, 2, 10),
    'a for in a sequence': ('SyntaxError', 'invalid syntax', 2, 10, 2, 13),
    'a whole comprehension in a sequence': ('SyntaxError', 'invalid syntax', 2, 10, 2, 13),
    'a star then a for in a sequence': ('SyntaxError', 'invalid syntax', 2, 11, 2, 14),
    'an if in a sequence': ('SyntaxError', 'invalid syntax', 2, 10, 2, 12),
    'a walrus in a sequence': ('SyntaxError', 'invalid syntax', 2, 10, 2, 12),
    'an equals in a sequence': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a lambda in a sequence': ('SyntaxError', 'invalid syntax', 2, 10, 2, 16),
    'a star element then a bracket': ('SyntaxError', 'invalid syntax', 2, 14, 2, 15),
    'in a nested sequence': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'in a sequence after an element': ('SyntaxError', 'invalid syntax', 2, 14, 2, 15),
    'in an alternative': ('SyntaxError', 'invalid syntax', 2, 15, 2, 16),
    'in a group in a sequence': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    "in a class pattern's sequence": ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    "in a keyword pattern's sequence": ('SyntaxError', 'invalid syntax', 2, 14, 2, 15),
    "in a mapping value's sequence": ('SyntaxError', 'invalid syntax', 2, 14, 2, 15),
    'in a later case': ('SyntaxError', 'invalid syntax', 4, 10, 4, 11),
    'in a nested match': ('SyntaxError', 'invalid syntax', 4, 12, 4, 13),
    'with a colon after the bracket': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a guard after a capture target in a sequence': ('SyntaxError', 'invalid syntax', 2, 15, 2, 17),
    'a guard with else after a capture target in a sequence': ('SyntaxError', 'invalid syntax', 2, 15, 2, 17),
    'pass as a mapping value': ('SyntaxError', 'invalid syntax', 2, 11, 2, 15),
    'continue as a mapping value': ('SyntaxError', 'invalid syntax', 2, 11, 2, 19),
    'pass as a keyword pattern': ('SyntaxError', 'invalid syntax', 2, 11, 2, 15),
    'pass in a sequence': ('SyntaxError', 'invalid syntax', 2, 8, 2, 12),
    'an interrupted string in a sequence': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'an interrupted string in a group': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'an interrupted string in a class pattern': ('SyntaxError', 'invalid syntax', 2, 13, 2, 14),
    'an interrupted string as a keyword pattern': ('SyntaxError', 'invalid syntax', 2, 15, 2, 16),
    'an interrupted string in a mapping value': ('SyntaxError', 'invalid syntax', 2, 15, 2, 16),
    'an interrupted string as a mapping key': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'an interrupted string as an alternative': ('SyntaxError', 'invalid syntax', 2, 16, 2, 17),
    'a string interrupted by a number': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a string interrupted by a subscript': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a string interrupted by an attribute': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'adjacent strings interrupted': ('SyntaxError', 'invalid syntax', 2, 16, 2, 17),
    'an interrupted string with its bracket open': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a string then a bracket in a sequence': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a string then a name then a bracket': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a string then a bracket in a mapping': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a string then a bracket in a class pattern': ('SyntaxError', 'invalid syntax', 2, 13, 2, 14),
    'case as a name, subscripted': ('SyntaxError', "'(' was never closed", 1, 8, 1, 0),
    'case as a name in a case body': ('SyntaxError', "'(' was never closed", 3, 10, 3, 0),
    'match as a name, subscripted': ('SyntaxError', "'(' was never closed", 1, 9, 1, 0),
    'a subscript in a guard': ('SyntaxError', "'(' was never closed", 2, 16, 2, 0),
    'an interrupted string in a guard': ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 2, 17, 2, 18),
    'an interrupted string in a list': ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 1, 10, 1, 11),
    'an interrupted string in a call': ('SyntaxError', 'invalid syntax. Is this intended to be part of the string?', 1, 7, 1, 8),
    'pass as a dict value': ('SyntaxError', "'{' was never closed", 1, 5, 1, 0),
    'pass as a keyword argument': ('SyntaxError', "'(' was never closed", 1, 2, 1, 0),
    'pass as a target in a sequence': ('SyntaxError', "'[' was never closed", 2, 7, 2, 0),
    'pass after an attribute target and a guard in a sequence': ('SyntaxError', "'[' was never closed", 2, 7, 2, 0),
    'a bracket a pattern reads to the end': ('SyntaxError', "'(' was never closed", 2, 11, 2, 0),
    'a dotted class pattern left open in a sequence': ('SyntaxError', "'(' was never closed", 2, 12, 2, 0),
    'a class pattern left open as a second element': ('SyntaxError', "'(' was never closed", 2, 13, 2, 0),
    'a bracket at the start of a pattern': ('SyntaxError', "'(' was never closed", 2, 8, 2, 0),
    'a missing colon after a sequence': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'nested sequences compile': 'compiled',
    'strings in patterns compile': 'compiled',
    'the sequence patterns match at run time': [('nested', 4, [5, 6]), ('strings', [1, 2]), ('inner', 7), 'other'],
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
