"""A missing comma after a parenthesized expression is reported from inside
the parentheses.

CPython's ``(x)`` is the node for ``x`` itself: a group makes no node of its
own.  The missing-comma rule reports from the head node to the expression
after it (``RAISE_SYNTAX_ERROR_KNOWN_RANGE(a, b, ...)``), so ``f((x) y)``
starts at ``x``.  A tuple and a generator expression are nodes of their own,
and start at their ``(``.  Grail started at the first token of the head,
which for a group is the ``(`` (#3128).

The rule also leaves a legacy ``print`` or ``exec`` alone, and that test is
of the node too, so ``f((print) y)`` is plain ``invalid syntax`` at ``y``.
The rule's other exclusions, a soft keyword or a NAME before a string, look
at tokens, so they never apply to a group.

A group that spans lines is checked from its start only: CPython measures
the end of such an error against its start line (#3175).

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
        return (e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)


def start_of(src):
    try:
        compile(src, '?', 'exec')
        return 'compiled'
    except SyntaxError as e:
        return (e.msg, e.lineno, e.offset)


def rendered(src):
    try:
        compile(src, '?', 'exec')
        return 'compiled'
    except SyntaxError as e:
        return traceback.format_exception_only(e)[1:-1]


CASES = {
    # A group: from its contents.
    'a name in a group': 'f((x) y)\n',
    'a name in two groups': 'f(((x)) y)\n',
    'a name in a group with spaces': 'f(( x ) y)\n',
    'a group in a list': '[(x) y]\n',
    'a group in a set': '{(x) y}\n',
    'a group then a number': 'f((x) 1)\n',
    'a group then a string': 'f((x) "s")\n',
    'a yield in a group': 'def g():\n    f((yield) y)\n',
    'a yield of a tuple in a group': 'def g():\n    f((yield 1, 2) y)\n',
    'an await in a group': 'async def g():\n    f((await x) y)\n',
    'a lambda with two parameters in a group': 'f((lambda a, b: 1) y)\n',
    'a named expression in a group': 'f((x := 1) y)\n',
    'a not in a group': 'f((not x) y)\n',
    'a conditional in a group': 'f((a if b else c) y)\n',
    'a sum starting with a group, in a group': 'f(((x) + 1) y)\n',
    'a soft keyword in a group': 'f((match) y)\n',
    # Not a group: from the first token, as before.
    'a tuple': 'f((1, 2) y)\n',
    'a one-element tuple': 'f((1,) y)\n',
    'an empty tuple': 'f(() y)\n',
    'a generator expression': 'f((x for x in y) z)\n',
    'an async generator expression': 'async def g():\n    f((x async for x in y) z)\n',
    'a sum starting with a group': 'f((x) + 1 y)\n',
    'a call of a group': 'f((x)(1) y)\n',
    'an attribute of a group': 'f((x).a y)\n',
    'a subscript of a group': 'f((x)[0] y)\n',
    # The legacy print and exec in a group: no hint.
    'print in a group': 'f((print) y)\n',
    'exec in a group': 'f((exec) y)\n',
    'print in two groups': 'f(((print)) y)\n',
}

RESULTS = {name: error_of(src) for name, src in CASES.items()}

RESULTS['a group across lines, its start'] = start_of('f((\n x\n) y)\n')
RESULTS['a name in a group, rendered'] = rendered('f((x) y)\n')


EXPECTED = {
    'a name in a group': ('invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 8),
    'a name in two groups': ('invalid syntax. Perhaps you forgot a comma?', 1, 5, 1, 10),
    'a name in a group with spaces': ('invalid syntax. Perhaps you forgot a comma?', 1, 5, 1, 10),
    'a group in a list': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 7),
    'a group in a set': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 7),
    'a group then a number': ('invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 8),
    'a group then a string': ('invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 10),
    'a yield in a group': ('invalid syntax. Perhaps you forgot a comma?', 2, 8, 2, 16),
    'a yield of a tuple in a group': ('invalid syntax. Perhaps you forgot a comma?', 2, 8, 2, 21),
    'an await in a group': ('invalid syntax. Perhaps you forgot a comma?', 2, 8, 2, 18),
    'a lambda with two parameters in a group': ('invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 21),
    'a named expression in a group': ('invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 13),
    'a not in a group': ('invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 12),
    'a conditional in a group': ('invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 20),
    'a sum starting with a group, in a group': ('invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 14),
    'a soft keyword in a group': ('invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 12),
    'a tuple': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 11),
    'a one-element tuple': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 9),
    'an empty tuple': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 7),
    'a generator expression': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 19),
    'an async generator expression': ('invalid syntax. Perhaps you forgot a comma?', 2, 7, 2, 29),
    'a sum starting with a group': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 12),
    'a call of a group': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 11),
    'an attribute of a group': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 10),
    'a subscript of a group': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 11),
    'print in a group': ('invalid syntax', 1, 11, 1, 12),
    'exec in a group': ('invalid syntax', 1, 10, 1, 11),
    'print in two groups': ('invalid syntax', 1, 13, 1, 14),
    'a group across lines, its start': ('invalid syntax. Perhaps you forgot a comma?', 2, 2),
    'a name in a group, rendered': ['    f((x) y)\n', '       ^^^^\n'],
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
