"""A conditional whose condition fails after a prefix that parses is the conditional with no ``else``.

CPython's ``invalid_expression`` has ``a=disjunction 'if' b=disjunction
!('else'|':')``, raised as "expected 'else' after 'if' expression" from ``a``
to ``b``.  It runs in the error pass, and ``b`` is the longest prefix of the
condition that parses as a disjunction.  So ``y = a if b + else c`` is that
error over ``a if b``, because the ``+`` after the ``b`` is neither an ``else``
nor a colon.  ``b.``, ``b[]``, ``b + not``, a comparison or ``and`` left
without its operand, and a colon or comma after the operator are the same.

Grail parsed the whole condition and raised plain "invalid syntax" where that
parse failed, at the ``else`` (#3225).

Where no prefix parses (``a if + else c``, ``a if lambda: 1 else c``, ``a if
*b else c``), the rule does not apply and the error stays plain invalid
syntax.  An error with a message of its own inside the condition still
comes first: ``a if b + not c else d`` is the ``not`` after an operator.

Not covered: a conditional that runs onto a second line, such as ``y = (a if
b +\\n else c)``.  Its position matches, but CPython's ``text`` drops the first
line's newline (#3175).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
import traceback


def error_of(src):
    try:
        compile(src, '?', 'exec')
        return 'compiled'
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.text, e.end_lineno, e.end_offset)


def rendered(src):
    try:
        compile(src, '?', 'exec')
        return 'compiled'
    except SyntaxError as e:
        return traceback.format_exception_only(e)[1:-1]


CASES = {
    # The condition fails after a prefix that parses: the conditional with no
    # else, from its body to that prefix.
    'an operator and an else': 'y = a if b + else c\n',
    'a dot and an else': 'y = a if b. else c\n',
    'an empty subscript and an else': 'y = a if b[] else c\n',
    'an operator, a not and an else': 'y = a if b + not else c\n',
    'an operator at the end of the line': 'y = a if b +\n',
    'an operator after a longer prefix': 'y = a if b + c * else d\n',
    'an operator after a call': 'y = a if b(1) + else c\n',
    'a second dot': 'y = a if b.c. else d\n',
    'an operator after a not': 'y = a if not b + else c\n',
    'an operator after a comparison': 'y = a if b < c + else d\n',
    'an and with no operand after an or': 'y = a if b or c and else d\n',
    'an and and a not with no operand': 'y = a if b and not else c\n',
    'an is with no operand': 'y = a if b is else c\n',
    'a not in with no operand': 'y = a if b not in else c\n',
    'a power with no operand': 'y = a if b ** else c\n',
    'two minus signs and an else': 'y = a if b - - else c\n',
    'an operator and an else at the end': 'y = a if b + else\n',
    'an operator and a colon': 'y = a if b +: c\n',
    'a dot and a colon': 'y = a if b.: c\n',
    'an empty subscript and a colon': 'y = a if b[]: c\n',
    'an operator and a comma': 'y = a if b + , c\n',
    'an operator and a statement after the else': 'y = a if b + else pass\n',
    'a unary plus after an operator': 'y = a if b ++ else c\n',
    'a matrix multiplication': 'y = a if b @ else c\n',
    'a bitwise or': 'y = a if b | else c\n',
    'a tilde after the condition': 'y = a if b ~ else c\n',
    'an in with no operand': 'y = a if b in else c\n',
    'an equality with no operand': 'y = a if b == else c\n',
    'a dot after a sum': 'y = a if b.c + d. else e\n',
    'an operator after a slice': 'y = a if b[1:2] + else c\n',
    'a dot after an open slice': 'y = a if b[1:] . else c\n',
    'a lambda after an operator': 'y = a if b + lambda: 1 else c\n',
    'an operator after a chain of trailers': 'y = a if b.c[1](2) + else d\n',
    'an operator before a comment': 'y = a if b +  # c\n',

    # Inside brackets, and in the places an expression can be.
    'in a list': '[a if b + else c]\n',
    'in a call': 'f(a if b + else c)\n',
    'in parentheses': '(a if b + else c)\n',
    'in a set': '{a if b + else c}\n',
    'as a dict value': '{k: a if b + else c}\n',
    'as the element of a comprehension': '[a if b + else c for x in y]\n',
    'as the else of another conditional': 'y = a if b else c if d + else e\n',
    'as the body of another conditional': 'y = (a if b + else c) if d else e\n',
    'in a lambda': 'f = lambda: a if b + else c\n',
    'as an if condition': 'if a if b + else c: pass\n',
    'as a while condition': 'while a if b. else c: pass\n',
    'after return': 'def f():\n  return a if b + else c\n',
    'as a return annotation': 'def f() -> a if b +: pass\n',
    'as a default': 'def f(x=a if b + else c): pass\n',
    'as an annotation': 'x: a if b + else c = 1\n',
    'after a legacy print': 'print a if b + else c\n',
    'after assert': 'assert a if b + else c\n',
    'with an await in the condition': 'async def f():\n  y = a if await b + else c\n',
    'with a walrus in the condition': 'y = (a if b := c + else d)\n',
    'in an f-string': "f'{a if b + else c}'\n",
    'in an f-string, after a dot': "f'{a if b. else c}'\n",

    # No prefix of the condition parses: plain invalid syntax.
    'a unary plus with no operand': 'y = a if + else c\n',
    'no condition': 'y = a if else c\n',
    'a lambda as the condition': 'y = a if lambda: 1 else c\n',
    'a star as the condition': 'y = a if * else c\n',
    'a starred condition': 'y = a if *b else c\n',
    'a yield as the condition': 'y = a if yield else c\n',
    'an await with no operand': 'async def f():\n  y = a if await + else c\n',
    'a starred body': 'x = *a if b + else c,\n',
    'in a comprehension condition': '[x for x in y if b + else c]\n',

    # An error with a message of its own, or the tokenizer's, comes first.
    "a 'not' after an operator, with its operand": 'y = a if b + not c else d\n',
    "a 'not' after an operator, then another": 'y = a if b + not c + else d\n',
    'an unmatched bracket in the condition': 'y = a if ) else c\n',
    'an unmatched bracket after an operator': 'y = a if b + )\n',
    'a parenthesis never closed': 'y = a if b + (\n',
    'a bracket never closed': 'y = a if b + [\n',

    # Controls: a condition that parses whole.
    'a condition then no else': 'y = a if b\n',
    'a condition then a name': 'y = a if b c else d\n',
    'a condition then another if': 'y = a if b if c else d\n',
    'a walrus condition': 'y = a if b := 1 else c\n',
    'an else with nothing after it': 'y = a if b else\n',
    'an else with a statement after it': 'y = a if b else pass\n',
    'a valid conditional with a sum': 'y = a if b + c else d\n',
    'a valid conditional with trailers': 'y = a if b.c[1](2) else d\n',
    'a valid conditional on two lines': 'y = (a if b +\n c else d)\n',
}

RESULTS = {name: error_of(src) for name, src in CASES.items()}

RESULTS['an operator and an else, rendered'] = rendered('y = a if b + else c\n')
RESULTS['a dot and an else, rendered'] = rendered('y = a if b. else c\n')

EXPECTED = {
    'an operator and an else': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b + else c\n', 1, 11),
    'a dot and an else': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b. else c\n', 1, 11),
    'an empty subscript and an else': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b[] else c\n', 1, 11),
    'an operator, a not and an else': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b + not else c\n', 1, 11),
    'an operator at the end of the line': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b +\n', 1, 11),
    'an operator after a longer prefix': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b + c * else d\n', 1, 15),
    'an operator after a call': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b(1) + else c\n', 1, 14),
    'a second dot': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b.c. else d\n', 1, 13),
    'an operator after a not': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if not b + else c\n', 1, 15),
    'an operator after a comparison': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b < c + else d\n', 1, 15),
    'an and with no operand after an or': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b or c and else d\n', 1, 16),
    'an and and a not with no operand': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b and not else c\n', 1, 11),
    'an is with no operand': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b is else c\n', 1, 11),
    'a not in with no operand': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b not in else c\n', 1, 11),
    'a power with no operand': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b ** else c\n', 1, 11),
    'two minus signs and an else': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b - - else c\n', 1, 11),
    'an operator and an else at the end': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b + else\n', 1, 11),
    'an operator and a colon': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b +: c\n', 1, 11),
    'a dot and a colon': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b.: c\n', 1, 11),
    'an empty subscript and a colon': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b[]: c\n', 1, 11),
    'an operator and a comma': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b + , c\n', 1, 11),
    'an operator and a statement after the else': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b + else pass\n', 1, 11),
    'a unary plus after an operator': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b ++ else c\n', 1, 11),
    'a matrix multiplication': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b @ else c\n', 1, 11),
    'a bitwise or': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b | else c\n', 1, 11),
    'a tilde after the condition': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b ~ else c\n', 1, 11),
    'an in with no operand': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b in else c\n', 1, 11),
    'an equality with no operand': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b == else c\n', 1, 11),
    'a dot after a sum': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b.c + d. else e\n', 1, 17),
    'an operator after a slice': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b[1:2] + else c\n', 1, 16),
    'a dot after an open slice': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b[1:] . else c\n', 1, 15),
    'a lambda after an operator': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b + lambda: 1 else c\n', 1, 11),
    'an operator after a chain of trailers': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b.c[1](2) + else d\n', 1, 19),
    'an operator before a comment': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b +  # c\n', 1, 11),
    'in a list': ('SyntaxError', "expected 'else' after 'if' expression", 1, 2, '[a if b + else c]\n', 1, 8),
    'in a call': ('SyntaxError', "expected 'else' after 'if' expression", 1, 3, 'f(a if b + else c)\n', 1, 9),
    'in parentheses': ('SyntaxError', "expected 'else' after 'if' expression", 1, 2, '(a if b + else c)\n', 1, 8),
    'in a set': ('SyntaxError', "expected 'else' after 'if' expression", 1, 2, '{a if b + else c}\n', 1, 8),
    'as a dict value': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, '{k: a if b + else c}\n', 1, 11),
    'as the element of a comprehension': ('SyntaxError', "expected 'else' after 'if' expression", 1, 2, '[a if b + else c for x in y]\n', 1, 8),
    'as the else of another conditional': ('SyntaxError', "expected 'else' after 'if' expression", 1, 17, 'y = a if b else c if d + else e\n', 1, 23),
    'as the body of another conditional': ('SyntaxError', "expected 'else' after 'if' expression", 1, 6, 'y = (a if b + else c) if d else e\n', 1, 12),
    'in a lambda': ('SyntaxError', "expected 'else' after 'if' expression", 1, 13, 'f = lambda: a if b + else c\n', 1, 19),
    'as an if condition': ('SyntaxError', "expected 'else' after 'if' expression", 1, 4, 'if a if b + else c: pass\n', 1, 10),
    'as a while condition': ('SyntaxError', "expected 'else' after 'if' expression", 1, 7, 'while a if b. else c: pass\n', 1, 13),
    'after return': ('SyntaxError', "expected 'else' after 'if' expression", 2, 10, '  return a if b + else c\n', 2, 16),
    'as a return annotation': ('SyntaxError', "expected 'else' after 'if' expression", 1, 12, 'def f() -> a if b +: pass\n', 1, 18),
    'as a default': ('SyntaxError', "expected 'else' after 'if' expression", 1, 9, 'def f(x=a if b + else c): pass\n', 1, 15),
    'as an annotation': ('SyntaxError', "expected 'else' after 'if' expression", 1, 4, 'x: a if b + else c = 1\n', 1, 10),
    'after a legacy print': ('SyntaxError', "expected 'else' after 'if' expression", 1, 7, 'print a if b + else c\n', 1, 13),
    'after assert': ('SyntaxError', "expected 'else' after 'if' expression", 1, 8, 'assert a if b + else c\n', 1, 14),
    'with an await in the condition': ('SyntaxError', "expected 'else' after 'if' expression", 2, 7, '  y = a if await b + else c\n', 2, 19),
    'with a walrus in the condition': ('SyntaxError', "expected 'else' after 'if' expression", 1, 6, 'y = (a if b := c + else d)\n', 1, 12),
    'in an f-string': ('SyntaxError', "expected 'else' after 'if' expression", 1, 4, "f'{a if b + else c}'\n", 1, 10),
    'in an f-string, after a dot': ('SyntaxError', "expected 'else' after 'if' expression", 1, 4, "f'{a if b. else c}'\n", 1, 10),
    'a unary plus with no operand': ('SyntaxError', 'invalid syntax', 1, 12, 'y = a if + else c\n', 1, 16),
    'no condition': ('SyntaxError', 'invalid syntax', 1, 10, 'y = a if else c\n', 1, 14),
    'a lambda as the condition': ('SyntaxError', 'invalid syntax', 1, 10, 'y = a if lambda: 1 else c\n', 1, 16),
    'a star as the condition': ('SyntaxError', 'invalid syntax', 1, 10, 'y = a if * else c\n', 1, 11),
    'a starred condition': ('SyntaxError', 'invalid syntax', 1, 10, 'y = a if *b else c\n', 1, 11),
    'a yield as the condition': ('SyntaxError', 'invalid syntax', 1, 10, 'y = a if yield else c\n', 1, 15),
    'an await with no operand': ('SyntaxError', 'invalid syntax', 2, 18, '  y = a if await + else c\n', 2, 19),
    'a starred body': ('SyntaxError', 'invalid syntax', 1, 8, 'x = *a if b + else c,\n', 1, 10),
    'in a comprehension condition': ('SyntaxError', 'invalid syntax', 1, 22, '[x for x in y if b + else c]\n', 1, 26),
    "a 'not' after an operator, with its operand": ('SyntaxError', "'not' after an operator must be parenthesized", 1, 14, 'y = a if b + not c else d\n', 1, 19),
    "a 'not' after an operator, then another": ('SyntaxError', "'not' after an operator must be parenthesized", 1, 14, 'y = a if b + not c + else d\n', 1, 19),
    'an unmatched bracket in the condition': ('SyntaxError', "unmatched ')'", 1, 10, 'y = a if ) else c', 1, 10),
    'an unmatched bracket after an operator': ('SyntaxError', "unmatched ')'", 1, 14, 'y = a if b + )', 1, 14),
    'a parenthesis never closed': ('SyntaxError', "'(' was never closed", 1, 14, 'y = a if b + (\n', 1, 0),
    'a bracket never closed': ('SyntaxError', "'[' was never closed", 1, 14, 'y = a if b + [\n', 1, 0),
    'a condition then no else': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b\n', 1, 11),
    'a condition then a name': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b c else d\n', 1, 11),
    'a condition then another if': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b if c else d\n', 1, 11),
    'a walrus condition': ('SyntaxError', "expected 'else' after 'if' expression", 1, 5, 'y = a if b := 1 else c\n', 1, 11),
    'an else with nothing after it': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 16, 'y = a if b else\n', 1, 17),
    'an else with a statement after it': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 17, 'y = a if b else pass\n', 1, 21),
    'a valid conditional with a sum': 'compiled',
    'a valid conditional with trailers': 'compiled',
    'a valid conditional on two lines': 'compiled',
    'an operator and an else, rendered': ['    y = a if b + else c\n', '        ^^^^^^\n'],
    'a dot and an else, rendered': ['    y = a if b. else c\n', '        ^^^^^^\n'],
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
