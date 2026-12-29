"""Where ``expected 'else' after 'if' expression`` starts.

CPython's invalid_expression reports a conditional with no ``else`` from its
body to its condition (RAISE_SYNTAX_ERROR_KNOWN_RANGE(a, b)), and the range
starts where the body NODE starts.  Parentheses around an expression are not
part of its node, so ``(a) if x`` starts at the ``a``; a node the parentheses
belong to -- a tuple, a generator expression, an attribute, call or subscript
of a parenthesized primary, an operator whose left operand is parenthesized
-- starts at the ``(``.

Grail started the range at the first token of the conditional, which is the
opening parenthesis for a parenthesized body (#3477).  Where the condition is
cut short -- the longest prefix that parses is the condition, ``a if b + else
c'' -- the range ends where that prefix's node ends, inside its parentheses,
and Grail ended it at the prefix's last token, the ``)''.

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
    # The conditional with its else compiles, parenthesized or not.
    'a parenthesized body with an else': 'y = (a) if x else b\n',
    # Parentheses that are not part of the body's node.
    'a parenthesized name': '(a) if x\n',
    'a parenthesized operation': '(a + b) if x\n',
    'doubled parentheses': '((a)) if x\n',
    'an assigned value': 'y = (a) if x\n',
    'a list element': '[(a) if x]\n',
    'a lambda body': 'lambda: (a) if x\n',
    'inside parentheses': '((a) if x)\n',
    'a parenthesized yield': 'def f():\n (yield) if x\n',
    'a parenthesized walrus': '(a := 1) if x\n',
    # Its end stays within the length of the line the range starts on: past
    # that, CPython cuts the end column to it, which Grail does not (#3175).
    'a parenthesized body on its own line': '(\n abcdef\n) if x\n',
    'a call argument': 'f((a) if x)\n',
    'a return value': 'def f():\n return (a) if x\n',
    # The longest prefix of a condition that does not parse.
    'a condition cut short': '(a) if b + else c\n',
    'a condition cut short, assigned': 'y = ((a)) if b + else c\n',
    # Nodes the parentheses belong to start at the parenthesis.
    'a tuple': '(a, b) if x\n',
    'an empty tuple': '() if x\n',
    'a generator expression': '(y for y in z) if x\n',
    'an attribute of a parenthesized name': '(a).b if x\n',
    'a call of a parenthesized name': '(a)(1) if x\n',
    'a subscript of a parenthesized name': '(a)[0] if x\n',
    'an operation on a parenthesized name': '(a) + b if x\n',
    'a not before a parenthesized name': 'not (a) if x\n',
    'a minus before a parenthesized name': '-(a) if x\n',
    'an await of a parenthesized name': 'async def f():\n await (a) if x\n',
    'a tuple, the condition cut short': '(a, b) if b + else c\n',
    # Where the condition ends.
    'a parenthesized condition': 'a if (b)\n',
    'a parenthesized condition cut short': 'a if (b) + else c\n',
    'a doubly parenthesized condition cut short': 'a if ((b)) + else c\n',
    'a parenthesized condition before an operator': 'a if (b) +\n',
    'parenthesized body and condition, cut short': '(a) if (b) + else c\n',
    'a parenthesized tuple condition cut short': 'a if (b, c) + else d\n',
    'an attribute of a parenthesized condition cut short': 'a if (b).c + else d\n',
    # A body with no parentheses.
    'a name': 'a if x\n',
    'a list': '[a] if x\n',
    'a call': 'f(a) if x\n',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    'a parenthesized body with an else': 'compiled',
    'a parenthesized name': ('SyntaxError', "expected 'else' after 'if' expression", 1, 2, 1, 9),
    'a parenthesized operation': ('SyntaxError', "expected 'else' after 'if' expression", 1, 2, 1, 13),
    'doubled parentheses': ('SyntaxError', "expected 'else' after 'if' expression", 1, 3, 1, 11),
    'an assigned value': ('SyntaxError', "expected 'else' after 'if' expression", 1, 6, 1, 13),
    'a list element': ('SyntaxError', "expected 'else' after 'if' expression", 1, 3, 1, 10),
    'a lambda body': ('SyntaxError', "expected 'else' after 'if' expression", 1, 10, 1, 17),
    'inside parentheses': ('SyntaxError', "expected 'else' after 'if' expression", 1, 3, 1, 10),
    'a parenthesized yield': ('SyntaxError', "expected 'else' after 'if' expression", 2, 3, 2, 14),
    'a parenthesized walrus': ('SyntaxError', "expected 'else' after 'if' expression", 1, 2, 1, 14),
    'a parenthesized body on its own line': ('SyntaxError', "expected 'else' after 'if' expression", 2, 2, 3, 7),
    'a call argument': ('SyntaxError', "expected 'else' after 'if' expression", 1, 4, 1, 11),
    'a return value': ('SyntaxError', "expected 'else' after 'if' expression", 2, 10, 2, 17),
    'a condition cut short': ('SyntaxError', "expected 'else' after 'if' expression", 1, 2, 1, 9),
    'a condition cut short, assigned': ('SyntaxError', "expected 'else' after 'if' expression", 1, 7, 1, 15),
    'a tuple': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 12),
    'an empty tuple': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 8),
    'a generator expression': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 20),
    'an attribute of a parenthesized name': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 11),
    'a call of a parenthesized name': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 12),
    'a subscript of a parenthesized name': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 12),
    'an operation on a parenthesized name': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 13),
    'a not before a parenthesized name': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 13),
    'a minus before a parenthesized name': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 10),
    'an await of a parenthesized name': ('SyntaxError', "expected 'else' after 'if' expression", 2, 2, 2, 16),
    'a tuple, the condition cut short': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 12),
    'a parenthesized condition': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 8),
    'a parenthesized condition cut short': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 8),
    'a doubly parenthesized condition cut short': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 9),
    'a parenthesized condition before an operator': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 8),
    'parenthesized body and condition, cut short': ('SyntaxError', "expected 'else' after 'if' expression", 1, 2, 1, 10),
    'a parenthesized tuple condition cut short': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 12),
    'an attribute of a parenthesized condition cut short': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 11),
    'a name': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 7),
    'a list': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 9),
    'a call': ('SyntaxError', "expected 'else' after 'if' expression", 1, 1, 1, 10),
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
