"""A ``not`` after an arithmetic operator: where CPython reports it.

``3 + not 3`` and ``- not 3`` are refused over the ``not`` and its operand,
"'not' after an operator must be parenthesized" (``invalid_arithmetic`` and
``invalid_factor``).  Both rules are tried in CPython's second pass, and a PEG
rule's operand is the longest prefix that parses:

- When no prefix parses (``f(a + not)``, ``- not -``, ``a + not *b``), the
  rule fails, and the error is the generic "invalid syntax" at the ``not``.
  That is the furthest token CPython's first pass read, because nothing in
  the grammar takes a ``not`` after an arithmetic operator.  Grail reported
  the token after the ``not`` instead (#3218).
- When a prefix parses but the operand runs on into something that does not
  (``a + not x[]``), the message covers the ``not`` and that prefix
  (``not x``).  Grail reported plain "invalid syntax" where its parse of the
  operand failed.
- An error with a message of its own, raised inside the operand by one of
  its own invalid_ rules, stands: ``a + not f(x for x in y, 1)`` is
  "Generator expression must be parenthesized".  Grail already agreed.

After a del target, ``del a + not`` is plain invalid syntax at the ``+``:
del's targets end at the ``a``, so the operand is never parsed (#3226).
``y = a if b + not else c`` is in conditional_expected_else.py (#3225).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
import traceback


def error_of(src, mode='exec'):
    try:
        compile(src, '?', mode)
        return 'compiled'
    except SyntaxError as e:
        return (e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)


def rendered(src):
    try:
        compile(src, '?', 'exec')
        return 'compiled'
    except SyntaxError as e:
        return traceback.format_exception_only(e)[1:-1]


CASES = {
    # No operand parses: invalid syntax at the ``not``.
    'a call argument': 'f(a + not)\n',
    'after *': 'f(a * not)\n',
    'after -': 'x = a - not\n',
    'after /': 'x = a / not\n',
    'after //': 'x = a // not\n',
    'after %': 'x = a % not\n',
    'after @': 'x = a @ not\n',
    'after unary minus': 'x = -not\n',
    'after unary plus': 'x = +not\n',
    'after invert': 'f(~not)\n',
    'at the end of a line': 'a + not\n',
    'at the end of a line before a blank line': 'a + not\n\n',
    'with no space before it': 'a +not\n',
    'before an operator': 'x = a + not -\n',
    'before an operator that ends the line': 'a + not -\nb\n',
    'before a colon': 'x = a + not:\n',
    'in a list display': '[a + not]\n',
    'before a newline inside brackets': 'f(a + not\n)\n',
    'before a star': 'a + not *b\n',
    'before not and a star': 'a + not not *b\n',
    'before a unary minus and a star': 'a + not - *b\n',
    'before lambda': 'a + not lambda: 1\n',
    'before a bare lambda': 'a + not lambda\n',
    'before yield': 'a + not yield\n',
    'before another not': 'a + not not\n',
    'before in': 'a + not in b\n',
    'after unary minus, before in': '-not in b\n',
    'after unary minus, before a unary minus': '-not -\n',
    'after unary minus, before not': '-not not\n',
    'twice after unary minus': '- not - not\n',
    'before an error token': 'a + not $\n',
    'before a list that does not parse': 'a + not [1,,2]\n',
    'before a group that does not parse': 'a + not (x +)\n',
    'before a group with the same error': 'a + not (b + not)\n',
    'before a bare await': 'a - not await\n',
    'after a unary minus after an operator': 'a * - not\n',
    'a with item': 'with a + not:\n  pass\n',
    'a parameter default': 'def f(x=a + not): pass\n',
    'a lambda body': 'g = lambda: a + not\n',
    'a comprehension iterable': '[x for x in a + not]\n',
    'a dict key': '{a + not: 1}\n',
    'a keyword argument': 'f(k=a + not)\n',
    'an annotation': 'x: a + not = 1\n',
    'a return value': 'def f():\n  return a + not\n',
    'a for iterable': 'for x in a + not: pass\n',
    'after a leading not': 'not a + not\n',
    'a print call': 'print(a + not)\n',
    'an assert': 'assert a + not\n',
    'a chained assignment value': 'a = b = c + not\n',
    'an indented statement': 'if True:\n    a + not\n',
    'a class base': 'class C(a + not): pass\n',

    # A prefix parses: the message covers the ``not`` and that prefix.
    'a name then a dot': 'a + not b.\n',
    'an attribute then a dot': 'a + not a.b.\n',
    'after unary minus, a name then a dot': '-not x.\n',
    'after invert, attributes then a dot': '~not a.b.c.\n',
    'None then a dot': 'a + not None.\n',
    'a number attribute then a dot': 'a + not 1 .real.\n',
    'a negated name then a dot': 'a + not -x.\n',
    'an empty subscript': 'a + not x[]\n',
    'a subscript that does not parse': 'a + not x[1:2:3:4]\n',
    'an open subscript closed on the next line': 'f(a + not x[\n])\n',
    'the operand on the next line': 'f(a + not\n  x[])\n',
    'a call that does not parse': 'a + not f(**)\n',
    'after unary minus, a call that does not parse': '-not f(**)\n',
    'a sum then an operator': 'a + not x + y +\n',
    'a comparison then an operator': 'a + not x < y <\n',
    'a power with no exponent': 'a + not x ** \n',
    'a power then a dot': 'a + not x ** y.\n',
    'an f-string field': "f'{a + not x[]}'\n",

    # Already right, and must stay so.
    'a generator argument': 'a + not f(x for x in y, 1)\n',
    'after unary minus, a generator argument': '-not f(x for x in y, 1)\n',
    'a positional argument after a keyword': 'a + not f(a=1, b)\n',
    'a comprehension target': 'a + not [x, y for x in z]\n',
    'dict unpacking in a comprehension': 'a + not {**x for x in y}\n',
    'a missing comma in a call': 'a + not f(a b)\n',
    'a missing comma in a group': 'a + not (a b)\n',
    'after unary minus, a missing comma': '-not (a b)\n',
    'a bare star argument': 'a + not f(*)\n',
    'a keyword with no value': 'a + not f(x=)\n',
    'a keyword that is True': 'a + not f(True=1)\n',
    'a dict entry with no colon': 'a + not {1: 2, 3}\n',
    'a starred group': 'a + not (*b)\n',
    'an empty f-string field': 'a + not f"{}"\n',
    'a number': 'a + not 1\n',
    'after unary minus, a number': '-not 1\n',
    'after *, a name': 'a * not b\n',
    'two nots': 'a + not not b\n',
    'a number then another': 'a + not 1 2\n',
    'a call argument, a number then another': 'f(a + not 1 2)\n',
    'a legacy print': 'a + not print x\n',
    'a name then if': 'a + not b if c\n',
    'a number then if and else': 'a + not 1 if c else\n',
    'a group across lines': 'a + not (\n)\n',
    'a continuation line': 'a + not\\\n  b\n',
    'an assignment target': 'a + not x[0] = 1\n',
    'a name then for': 'a + not x for\n',
    'a call then an open call': 'a + not f(x)(\n)\n',
    'after **': 'x = a ** not\n',
    'after <<': 'x = a << not\n',
    'after <<, a subscript': 'a << not x[]\n',
    'after |': 'a | not\n',
    'a not in a group': 'a + (not)\n',
    'an f-string field with nothing after it': "f'{a + not}'\n",
    'an f-string field after unary minus': "f'{-not}'\n",
    'an unterminated string': 'a + not "abc\n',
    'an unclosed call': 'a + not x[1](\n',
    'after a del target': 'del a + not\n',
}

RESULTS = {name: error_of(src) for name, src in CASES.items()}

RESULTS['exec input with no newline'] = error_of('a + not', 'exec')
RESULTS['exec input with no newline, a prefix'] = error_of('a + not x[]', 'exec')
RESULTS['eval input'] = error_of('a + not', 'eval')
RESULTS['eval input, a call argument'] = error_of('f(a + not)', 'eval')
RESULTS['eval input, a prefix'] = error_of('a + not x[]', 'eval')
RESULTS['single input'] = error_of('a + not\n', 'single')
RESULTS['single input, a prefix'] = error_of('a + not x.\n', 'single')
RESULTS['a call argument, rendered'] = rendered('f(a + not)\n')
RESULTS['a prefix, rendered'] = rendered('a + not x[]\n')


EXPECTED = {
    'a call argument': ('invalid syntax', 1, 7, 1, 10),
    'after *': ('invalid syntax', 1, 7, 1, 10),
    'after -': ('invalid syntax', 1, 9, 1, 12),
    'after /': ('invalid syntax', 1, 9, 1, 12),
    'after //': ('invalid syntax', 1, 10, 1, 13),
    'after %': ('invalid syntax', 1, 9, 1, 12),
    'after @': ('invalid syntax', 1, 9, 1, 12),
    'after unary minus': ('invalid syntax', 1, 6, 1, 9),
    'after unary plus': ('invalid syntax', 1, 6, 1, 9),
    'after invert': ('invalid syntax', 1, 4, 1, 7),
    'at the end of a line': ('invalid syntax', 1, 5, 1, 8),
    'at the end of a line before a blank line': ('invalid syntax', 1, 5, 1, 8),
    'with no space before it': ('invalid syntax', 1, 4, 1, 7),
    'before an operator': ('invalid syntax', 1, 9, 1, 12),
    'before an operator that ends the line': ('invalid syntax', 1, 5, 1, 8),
    'before a colon': ('invalid syntax', 1, 9, 1, 12),
    'in a list display': ('invalid syntax', 1, 6, 1, 9),
    'before a newline inside brackets': ('invalid syntax', 1, 7, 1, 10),
    'before a star': ('invalid syntax', 1, 5, 1, 8),
    'before not and a star': ('invalid syntax', 1, 5, 1, 8),
    'before a unary minus and a star': ('invalid syntax', 1, 5, 1, 8),
    'before lambda': ('invalid syntax', 1, 5, 1, 8),
    'before a bare lambda': ('invalid syntax', 1, 5, 1, 8),
    'before yield': ('invalid syntax', 1, 5, 1, 8),
    'before another not': ('invalid syntax', 1, 5, 1, 8),
    'before in': ('invalid syntax', 1, 5, 1, 8),
    'after unary minus, before in': ('invalid syntax', 1, 2, 1, 5),
    'after unary minus, before a unary minus': ('invalid syntax', 1, 2, 1, 5),
    'after unary minus, before not': ('invalid syntax', 1, 2, 1, 5),
    'twice after unary minus': ('invalid syntax', 1, 3, 1, 6),
    'before an error token': ('invalid syntax', 1, 5, 1, 8),
    'before a list that does not parse': ('invalid syntax', 1, 5, 1, 8),
    'before a group that does not parse': ('invalid syntax', 1, 5, 1, 8),
    'before a group with the same error': ('invalid syntax', 1, 5, 1, 8),
    'before a bare await': ('invalid syntax', 1, 5, 1, 8),
    'after a unary minus after an operator': ('invalid syntax', 1, 7, 1, 10),
    'a with item': ('invalid syntax', 1, 10, 1, 13),
    'a parameter default': ('invalid syntax', 1, 13, 1, 16),
    'a lambda body': ('invalid syntax', 1, 17, 1, 20),
    'a comprehension iterable': ('invalid syntax', 1, 17, 1, 20),
    'a dict key': ('invalid syntax', 1, 6, 1, 9),
    'a keyword argument': ('invalid syntax', 1, 9, 1, 12),
    'an annotation': ('invalid syntax', 1, 8, 1, 11),
    'a return value': ('invalid syntax', 2, 14, 2, 17),
    'a for iterable': ('invalid syntax', 1, 14, 1, 17),
    'after a leading not': ('invalid syntax', 1, 9, 1, 12),
    'a print call': ('invalid syntax', 1, 11, 1, 14),
    'an assert': ('invalid syntax', 1, 12, 1, 15),
    'a chained assignment value': ('invalid syntax', 1, 13, 1, 16),
    'an indented statement': ('invalid syntax', 2, 9, 2, 12),
    'a class base': ('invalid syntax', 1, 13, 1, 16),
    'a name then a dot': ("'not' after an operator must be parenthesized", 1, 5, 1, 10),
    'an attribute then a dot': ("'not' after an operator must be parenthesized", 1, 5, 1, 12),
    'after unary minus, a name then a dot': ("'not' after an operator must be parenthesized", 1, 2, 1, 7),
    'after invert, attributes then a dot': ("'not' after an operator must be parenthesized", 1, 2, 1, 11),
    'None then a dot': ("'not' after an operator must be parenthesized", 1, 5, 1, 13),
    'a number attribute then a dot': ("'not' after an operator must be parenthesized", 1, 5, 1, 16),
    'a negated name then a dot': ("'not' after an operator must be parenthesized", 1, 5, 1, 11),
    'an empty subscript': ("'not' after an operator must be parenthesized", 1, 5, 1, 10),
    'a subscript that does not parse': ("'not' after an operator must be parenthesized", 1, 5, 1, 10),
    'an open subscript closed on the next line': ("'not' after an operator must be parenthesized", 1, 7, 1, 12),
    'the operand on the next line': ("'not' after an operator must be parenthesized", 1, 7, 2, 4),
    'a call that does not parse': ("'not' after an operator must be parenthesized", 1, 5, 1, 10),
    'after unary minus, a call that does not parse': ("'not' after an operator must be parenthesized", 1, 2, 1, 7),
    'a sum then an operator': ("'not' after an operator must be parenthesized", 1, 5, 1, 14),
    'a comparison then an operator': ("'not' after an operator must be parenthesized", 1, 5, 1, 14),
    'a power with no exponent': ("'not' after an operator must be parenthesized", 1, 5, 1, 10),
    'a power then a dot': ("'not' after an operator must be parenthesized", 1, 5, 1, 15),
    'an f-string field': ("'not' after an operator must be parenthesized", 1, 8, 1, 13),
    'a generator argument': ('Generator expression must be parenthesized', 1, 11, 1, 23),
    'after unary minus, a generator argument': ('Generator expression must be parenthesized', 1, 8, 1, 20),
    'a positional argument after a keyword': ('positional argument follows keyword argument', 1, 17, 1, 18),
    'a comprehension target': ('did you forget parentheses around the comprehension target?', 1, 10, 1, 14),
    'dict unpacking in a comprehension': ('dict unpacking cannot be used in dict comprehension', 1, 10, 1, 12),
    'a missing comma in a call': ('invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14),
    'a missing comma in a group': ('invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13),
    'after unary minus, a missing comma': ('invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10),
    'a bare star argument': ('Invalid star expression', 1, 12, 1, 13),
    'a keyword with no value': ('expected argument value expression', 1, 11, 1, 13),
    'a keyword that is True': ('cannot assign to True', 1, 11, 1, 16),
    'a dict entry with no colon': ("':' expected after dictionary key", 1, 16, 1, 0),
    'a starred group': ('cannot use starred expression here', 1, 10, 1, 12),
    'an empty f-string field': ("f-string: valid expression required before '}'", 1, 12, 1, 13),
    'a number': ("'not' after an operator must be parenthesized", 1, 5, 1, 10),
    'after unary minus, a number': ("'not' after an operator must be parenthesized", 1, 2, 1, 7),
    'after *, a name': ("'not' after an operator must be parenthesized", 1, 5, 1, 10),
    'two nots': ("'not' after an operator must be parenthesized", 1, 5, 1, 14),
    'a number then another': ("'not' after an operator must be parenthesized", 1, 5, 1, 10),
    'a call argument, a number then another': ("'not' after an operator must be parenthesized", 1, 7, 1, 12),
    'a legacy print': ("'not' after an operator must be parenthesized", 1, 5, 1, 14),
    'a name then if': ("'not' after an operator must be parenthesized", 1, 5, 1, 10),
    'a number then if and else': ("'not' after an operator must be parenthesized", 1, 5, 1, 10),
    'a group across lines': ("'not' after an operator must be parenthesized", 1, 5, 2, 2),
    'a continuation line': ("'not' after an operator must be parenthesized", 1, 5, 2, 4),
    'an assignment target': ("'not' after an operator must be parenthesized", 1, 5, 1, 13),
    'a name then for': ("'not' after an operator must be parenthesized", 1, 5, 1, 10),
    'a call then an open call': ("'not' after an operator must be parenthesized", 1, 5, 2, 2),
    'after **': ('invalid syntax', 1, 10, 1, 13),
    'after <<': ('invalid syntax', 1, 10, 1, 13),
    'after <<, a subscript': ('invalid syntax', 1, 6, 1, 9),
    'after |': ('invalid syntax', 1, 5, 1, 8),
    'a not in a group': ('invalid syntax', 1, 9, 1, 10),
    'an f-string field with nothing after it': ("f-string: expecting '=', or '!', or ':', or '}'", 1, 6, 1, 7),
    'an f-string field after unary minus': ("f-string: expecting a valid expression after '{'", 1, 4, 1, 5),
    'an unterminated string': ('unterminated string literal (detected at line 1)', 1, 9, 1, 9),
    'an unclosed call': ("'(' was never closed", 1, 13, 1, 0),
    'after a del target': ('invalid syntax', 1, 7, 1, 8),
    'exec input with no newline': ('invalid syntax', 1, 5, 1, 8),
    'exec input with no newline, a prefix': ("'not' after an operator must be parenthesized", 1, 5, 1, 10),
    'eval input': ('invalid syntax', 1, 5, 1, 8),
    'eval input, a call argument': ('invalid syntax', 1, 7, 1, 10),
    'eval input, a prefix': ("'not' after an operator must be parenthesized", 1, 5, 1, 10),
    'single input': ('invalid syntax', 1, 5, 1, 8),
    'single input, a prefix': ("'not' after an operator must be parenthesized", 1, 5, 1, 10),
    'a call argument, rendered': ['    f(a + not)\n', '          ^^^\n'],
    'a prefix, rendered': ['    a + not x[]\n', '        ^^^^^\n'],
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
