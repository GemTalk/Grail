"""A literal in a ``case`` pattern is read as CPython's literal_expr reads it.

CPython's grammar (Grammar/python.gram) takes a literal pattern, or a mapping
pattern's literal key, token by token:

- ``None``, ``True``, ``False``, or strings (bytes and f-strings included;
  an f-string is refused later, by the compiler);
- signed_number ``!('+' | '-')``: a NUMBER, or ``-`` and a NUMBER;
- complex_number: a signed real number, ``+`` or ``-``, and an imaginary
  number, where each side is ONE NUMBER.  The real part is checked
  ("real number required in complex literal") as soon as it is read, before
  the token after the operator is, and the imaginary part as soon as that is
  ("imaginary number required in complex literal"), each at that NUMBER.

Anything else is plain invalid syntax at the token the rule could not take.
Grail parsed a whole bitwise-xor expression there and checked it afterwards
(#3352), so:

- ``case 1 + (2j):``, ``case -(1):``, ``case {(1): y}:`` and ``case 'a'.b:``
  compiled;
- ``case 1 + x:`` was the imaginary-number error and ``case -x:`` or
  ``case 1 * 2:`` "patterns may only match literals and attribute lookups",
  each over the whole expression;
- ``case 1 + 2 + 3j:`` was the real-number error at the ``1 + 2``, where
  CPython stops at the ``2``;
- and the expression could read on past a bracket the source never closes,
  to the end of the input: ``case 1 (`` and ``case 1 + 2 (`` were
  "'(' was never closed", where CPython reports what it found at the ``(``
  and at the ``2``.  The first is #3342's first example.

Not covered: the same bracket rows inside a sequence pattern (``case [1 (``),
where Grail still reads the ``[`` after ``case`` as a subscript (#3342).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import ast
import sys


def error_of(src):
    try:
        compile(src, '<test>', 'exec')
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)
    return 'compiled'


def case(pattern, tail=':\n  pass\n'):
    return 'match y:\n case ' + pattern + tail


CASES = {
    # Plain invalid syntax, at the token literal_expr cannot take.
    'a parenthesized imaginary part': case('1 + (2j)'),
    'a minus before a group': case('-(1)'),
    'an attribute of a string': case("'a'.b"),
    'a name as the imaginary part': case('1 + x'),
    'a minus before a name': case('-x'),
    'a product': case('1 * 2'),
    'a power': case('1 ** 2'),
    'two minuses': case('--1'),
    'a signed imaginary part': case('1 + -2j'),
    'an attribute of the imaginary part': case('1 + 2j.real'),
    'a second sum': case('1 + 2j + 3j'),
    'a unary plus': case('+1'),
    'an inversion': case('~1'),
    'an ellipsis': case('...'),
    'a not': case('not 1'),
    'an attribute of a number': case('1 .real'),
    'a call of a number': case('1()'),
    'a subscript of a number': case('1[0]'),
    'a sum of strings': case("'a' + 'b'"),
    'two numbers': case('1 2'),
    'a complex number then a number': case('1 + 2j 3'),
    'a parenthesized key': case('{(1): y}'),
    'a key with a name as the imaginary part': case('{1 + x: y}'),
    'a key with a minus before a name': case('{-x: y}'),
    'a product as a key': case('{1 * 2: y}'),
    'an ellipsis as a key': case('{...: y}'),
    'in a sequence': case('[1 + x]'),
    'in a class pattern': case('e(1 + x)'),
    'a keyword pattern': case('e(a=-x)'),
    'in a group': case('(1 + (2j))'),
    'an alternative': case('0 | -x'),
    # The real and imaginary checks, at the NUMBER that fails.
    'a real part then a sum': case('1 + 2 + 3j'),
    'a real part then a call': case('1 + 2 ()'),
    'two real parts': case('1 + 2'),
    'a negative and a real part': case('-1 + 2'),
    'a float and a real part': case('1.5 + 2'),
    'two imaginary parts': case('1j + 2j'),
    'a negative imaginary real part': case('-1j + 2j'),
    'an imaginary part then a name': case('1j + x'),
    'two imaginary parts as a key': case('{1j + 2j: y}'),
    'two real parts as a key': case('{1 + 2: y}'),
    'two real parts in a sequence': case('[1 + 2]'),
    'a difference of real parts in a class pattern': case('e(1 - 2)'),
    # A bracket never closed on the pattern's line: the literal stops reading.
    'a number then a bracket': case('1', ' (\n'),
    'a negative number then a bracket': case('-1', ' (\n'),
    'a real part then a bracket': case('1 + 2', ' (\n'),
    'two imaginary parts then a bracket': case('1j + 2j', ' (\n'),
    'an operator then a bracket': case('1 +', ' (\n'),
    'a minus then a bracket': case('-', ' (\n'),
    'a key then a bracket': case('{1', ' (\n'),
    'a name as the imaginary part then a bracket': case('1 + x', ' (\n'),
    # Controls: literals CPython takes.
    'a number': case('1'),
    'a negative float': case('-1.5'),
    'a complex number': case('1 + 2j'),
    'a negative complex difference': case('-1 - 2j'),
    'a hexadecimal real part': case('0x10 + 1J'),
    'adjacent strings': case("'a' 'b'"),
    'adjacent bytes': case("b'a' b'b'"),
    'singletons': case('None | True | False'),
    'complex and negative keys': case("{1 + 2j: a, -1: b, 'k': c}"),
    'a complex number in a class pattern': case('e(-1 + 2j, a=1 - 2j)'),
    'a complex number as an alternative, then as': case('0 | 1 + 2j as z'),
    'a guard after a literal': case('-1 if y'),
}

RESULTS = {name: error_of(src) for name, src in CASES.items()}

# The AST of what is taken.
for name, pattern in [('ast of a negative number', '-1'),
                      ('ast of a complex number', '-1 + 2j'),
                      ('ast of a complex key', '{1 - 2j: y}')]:
    tree = ast.parse(case(pattern))
    RESULTS[name] = ast.dump(tree.body[0].cases[0].pattern)


def kind(value):
    match value:
        case 1 + 2j:
            return 'complex'
        case -1 - 2j:
            return 'negative complex'
        case -1:
            return 'negative'
        case 1.5:
            return 'float'
        case 'a' 'b':
            return 'str'
        case b'x' b'y':
            return 'bytes'
        case {1 + 2j: v}:
            return ('complex key', v)
        case {-1: v}:
            return ('negative key', v)
        case None:
            return 'none'
        case True:
            return 'true'
        case _:
            return 'other'


RESULTS['the literals match at run time'] = [
    kind(1 + 2j), kind(-1 - 2j), kind(-1), kind(1.5), kind('ab'), kind(b'xy'),
    kind({1 + 2j: 5}), kind({-1: 6}), kind(None), kind(True), kind(1)]


EXPECTED = {
    'a parenthesized imaginary part': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'a minus before a group': ('SyntaxError', 'invalid syntax', 2, 8, 2, 9),
    'an attribute of a string': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a name as the imaginary part': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'a minus before a name': ('SyntaxError', 'invalid syntax', 2, 8, 2, 9),
    'a product': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a power': ('SyntaxError', 'invalid syntax', 2, 9, 2, 11),
    'two minuses': ('SyntaxError', 'invalid syntax', 2, 8, 2, 9),
    'a signed imaginary part': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'an attribute of the imaginary part': ('SyntaxError', 'invalid syntax', 2, 13, 2, 14),
    'a second sum': ('SyntaxError', 'invalid syntax', 2, 14, 2, 15),
    'a unary plus': ('SyntaxError', 'invalid syntax', 2, 7, 2, 8),
    'an inversion': ('SyntaxError', 'invalid syntax', 2, 7, 2, 8),
    'an ellipsis': ('SyntaxError', 'invalid syntax', 2, 7, 2, 10),
    'a not': ('SyntaxError', 'invalid syntax', 2, 7, 2, 10),
    'an attribute of a number': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a call of a number': ('SyntaxError', 'invalid syntax', 2, 8, 2, 9),
    'a subscript of a number': ('SyntaxError', 'invalid syntax', 2, 8, 2, 9),
    'a sum of strings': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'two numbers': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a complex number then a number': ('SyntaxError', 'invalid syntax', 2, 14, 2, 15),
    'a parenthesized key': ('SyntaxError', 'invalid syntax', 2, 8, 2, 9),
    'a key with a name as the imaginary part': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a key with a minus before a name': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a product as a key': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'an ellipsis as a key': ('SyntaxError', 'invalid syntax', 2, 8, 2, 11),
    'in a sequence': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'in a class pattern': ('SyntaxError', 'invalid syntax', 2, 13, 2, 14),
    'a keyword pattern': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'in a group': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'an alternative': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a real part then a sum': ('SyntaxError', 'imaginary number required in complex literal', 2, 11, 2, 12),
    'a real part then a call': ('SyntaxError', 'imaginary number required in complex literal', 2, 11, 2, 12),
    'two real parts': ('SyntaxError', 'imaginary number required in complex literal', 2, 11, 2, 12),
    'a negative and a real part': ('SyntaxError', 'imaginary number required in complex literal', 2, 12, 2, 13),
    'a float and a real part': ('SyntaxError', 'imaginary number required in complex literal', 2, 13, 2, 14),
    'two imaginary parts': ('SyntaxError', 'real number required in complex literal', 2, 7, 2, 9),
    'a negative imaginary real part': ('SyntaxError', 'real number required in complex literal', 2, 8, 2, 10),
    'an imaginary part then a name': ('SyntaxError', 'real number required in complex literal', 2, 7, 2, 9),
    'two imaginary parts as a key': ('SyntaxError', 'real number required in complex literal', 2, 8, 2, 10),
    'two real parts as a key': ('SyntaxError', 'imaginary number required in complex literal', 2, 12, 2, 13),
    'two real parts in a sequence': ('SyntaxError', 'imaginary number required in complex literal', 2, 12, 2, 13),
    'a difference of real parts in a class pattern': ('SyntaxError', 'imaginary number required in complex literal', 2, 13, 2, 14),
    'a number then a bracket': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a negative number then a bracket': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a real part then a bracket': ('SyntaxError', 'imaginary number required in complex literal', 2, 11, 2, 12),
    'two imaginary parts then a bracket': ('SyntaxError', 'real number required in complex literal', 2, 7, 2, 9),
    'an operator then a bracket': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'a minus then a bracket': ('SyntaxError', 'invalid syntax', 2, 9, 2, 10),
    'a key then a bracket': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a name as the imaginary part then a bracket': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'a number': 'compiled',
    'a negative float': 'compiled',
    'a complex number': 'compiled',
    'a negative complex difference': 'compiled',
    'a hexadecimal real part': 'compiled',
    'adjacent strings': 'compiled',
    'adjacent bytes': 'compiled',
    'singletons': 'compiled',
    'complex and negative keys': 'compiled',
    'a complex number in a class pattern': 'compiled',
    'a complex number as an alternative, then as': 'compiled',
    'a guard after a literal': 'compiled',
    'ast of a negative number': 'MatchValue(value=UnaryOp(op=USub(), operand=Constant(value=1)))',
    'ast of a complex number': 'MatchValue(value=BinOp(left=UnaryOp(op=USub(), operand=Constant(value=1)), op=Add(), right=Constant(value=2j)))',
    'ast of a complex key': "MatchMapping(keys=[BinOp(left=Constant(value=1), op=Sub(), right=Constant(value=2j))], patterns=[MatchAs(name='y')])",
    'the literals match at run time': ['complex', 'negative complex', 'negative', 'float', 'str', 'bytes', ('complex key', 5), ('negative key', 6), 'none', 'true', 'other'],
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
