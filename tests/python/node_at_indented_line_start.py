"""A target or expression that begins an indented line.

The tokenizer gives an INDENT or DEDENT marker the source position of the
first token on its line.  Grail looks up a node's first token by its
position (PythonParser >> ___tokenIndexAt___:), and that lookup answered
the marker, so for a node that begins an indented line its callers never
saw the real token (#3431):

  * an annotated tuple was taken as unparenthesized: ``(x, y): int`` was
    reported at the ``x``, and ``(): int`` failed on its first element with
    an internal error, 2019, that no ``except`` catches;
  * an f-string or t-string target was named a ``function call``;
  * ``True = 1`` and ``(x for x in y) = 1`` got the "Maybe you meant '=='"
    hint, which CPython's lookahead leaves out for those atoms.

At the top level, and after a ``;``, every row already agreed.  Those rows
are the controls, with statements that look at no token.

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


CONTEXTS = {
    'in a def': 'def f():\n    {s}\n',
    'after a dedent': 'if 1:\n    if 2:\n        pass\n    {s}\n',
    'in an else block': 'if 1:\n    pass\nelse:\n    {s}\n',
    'in a class': 'class C:\n    {s}\n',
    'two levels in': 'def f():\n    def g():\n        {s}\n',
}

STATEMENTS = {
    'an annotated empty tuple': '(): int',
    'an annotated tuple': '(x, y): int',
    'an annotated tuple with a value': '(x, y): int = 1',
    'an f-string assigned': "f'{x}' = 1",
    'an f-string augmented': "f'{x}' += 1",
    'a t-string assigned': "t'{x}' = 1",
    'True assigned': 'True = 1',
    'None assigned': 'None = 1',
    'a generator assigned': '(x for x in y) = 1',
}

CONTROLS = {
    'an annotated list': '[x]: int',
    'an annotated empty list': '[]: int',
    'a tuple then a name, annotated': '(x, y), z: int',
    'an f-string deleted': 'del f"{x}"',
    'a list comprehension assigned': '[x for x in y] = 1',
    'a call assigned': 'f() = 1',
    'a sum assigned': '(a + b) = 1',
    'a name annotated': 'x: int',
}

CASES = {}
for name, s in STATEMENTS.items():
    for where, c in CONTEXTS.items():
        CASES[name + ' ' + where] = c.format(s=s)

# Controls.
for name, s in STATEMENTS.items():
    CASES[name + ' at the top level'] = s + '\n'
    CASES[name + ' after a semicolon'] = 'x = 1; ' + s + '\n'
for name, s in CONTROLS.items():
    CASES[name + ' in a def'] = CONTEXTS['in a def'].format(s=s)
    CASES[name + ' after a dedent'] = CONTEXTS['after a dedent'].format(s=s)

RESULTS = {k: error_of(v) for k, v in CASES.items()}


def body():
    x = []
    (y): int = 1
    [x] = [y]
    return x


RESULTS['an indented parenthesized target binds at run time'] = body()


EXPECTED = {
    'an annotated empty tuple in a def': ('SyntaxError', 'only single target (not tuple) can be annotated', 2, 5, 2, 7),
    'an annotated empty tuple after a dedent': ('SyntaxError', 'only single target (not tuple) can be annotated', 4, 5, 4, 7),
    'an annotated empty tuple in an else block': ('SyntaxError', 'only single target (not tuple) can be annotated', 4, 5, 4, 7),
    'an annotated empty tuple in a class': ('SyntaxError', 'only single target (not tuple) can be annotated', 2, 5, 2, 7),
    'an annotated empty tuple two levels in': ('SyntaxError', 'only single target (not tuple) can be annotated', 3, 9, 3, 11),
    'an annotated tuple in a def': ('SyntaxError', 'only single target (not tuple) can be annotated', 2, 5, 2, 11),
    'an annotated tuple after a dedent': ('SyntaxError', 'only single target (not tuple) can be annotated', 4, 5, 4, 11),
    'an annotated tuple in an else block': ('SyntaxError', 'only single target (not tuple) can be annotated', 4, 5, 4, 11),
    'an annotated tuple in a class': ('SyntaxError', 'only single target (not tuple) can be annotated', 2, 5, 2, 11),
    'an annotated tuple two levels in': ('SyntaxError', 'only single target (not tuple) can be annotated', 3, 9, 3, 15),
    'an annotated tuple with a value in a def': ('SyntaxError', 'only single target (not tuple) can be annotated', 2, 5, 2, 11),
    'an annotated tuple with a value after a dedent': ('SyntaxError', 'only single target (not tuple) can be annotated', 4, 5, 4, 11),
    'an annotated tuple with a value in an else block': ('SyntaxError', 'only single target (not tuple) can be annotated', 4, 5, 4, 11),
    'an annotated tuple with a value in a class': ('SyntaxError', 'only single target (not tuple) can be annotated', 2, 5, 2, 11),
    'an annotated tuple with a value two levels in': ('SyntaxError', 'only single target (not tuple) can be annotated', 3, 9, 3, 15),
    'an f-string assigned in a def': ('SyntaxError', "cannot assign to f-string expression here. Maybe you meant '==' instead of '='?", 2, 5, 2, 11),
    'an f-string assigned after a dedent': ('SyntaxError', "cannot assign to f-string expression here. Maybe you meant '==' instead of '='?", 4, 5, 4, 11),
    'an f-string assigned in an else block': ('SyntaxError', "cannot assign to f-string expression here. Maybe you meant '==' instead of '='?", 4, 5, 4, 11),
    'an f-string assigned in a class': ('SyntaxError', "cannot assign to f-string expression here. Maybe you meant '==' instead of '='?", 2, 5, 2, 11),
    'an f-string assigned two levels in': ('SyntaxError', "cannot assign to f-string expression here. Maybe you meant '==' instead of '='?", 3, 9, 3, 15),
    'an f-string augmented in a def': ('SyntaxError', "'f-string expression' is an illegal expression for augmented assignment", 2, 5, 2, 11),
    'an f-string augmented after a dedent': ('SyntaxError', "'f-string expression' is an illegal expression for augmented assignment", 4, 5, 4, 11),
    'an f-string augmented in an else block': ('SyntaxError', "'f-string expression' is an illegal expression for augmented assignment", 4, 5, 4, 11),
    'an f-string augmented in a class': ('SyntaxError', "'f-string expression' is an illegal expression for augmented assignment", 2, 5, 2, 11),
    'an f-string augmented two levels in': ('SyntaxError', "'f-string expression' is an illegal expression for augmented assignment", 3, 9, 3, 15),
    'a t-string assigned in a def': ('SyntaxError', "cannot assign to t-string expression here. Maybe you meant '==' instead of '='?", 2, 5, 2, 11),
    'a t-string assigned after a dedent': ('SyntaxError', "cannot assign to t-string expression here. Maybe you meant '==' instead of '='?", 4, 5, 4, 11),
    'a t-string assigned in an else block': ('SyntaxError', "cannot assign to t-string expression here. Maybe you meant '==' instead of '='?", 4, 5, 4, 11),
    'a t-string assigned in a class': ('SyntaxError', "cannot assign to t-string expression here. Maybe you meant '==' instead of '='?", 2, 5, 2, 11),
    'a t-string assigned two levels in': ('SyntaxError', "cannot assign to t-string expression here. Maybe you meant '==' instead of '='?", 3, 9, 3, 15),
    'True assigned in a def': ('SyntaxError', 'cannot assign to True', 2, 5, 2, 9),
    'True assigned after a dedent': ('SyntaxError', 'cannot assign to True', 4, 5, 4, 9),
    'True assigned in an else block': ('SyntaxError', 'cannot assign to True', 4, 5, 4, 9),
    'True assigned in a class': ('SyntaxError', 'cannot assign to True', 2, 5, 2, 9),
    'True assigned two levels in': ('SyntaxError', 'cannot assign to True', 3, 9, 3, 13),
    'None assigned in a def': ('SyntaxError', 'cannot assign to None', 2, 5, 2, 9),
    'None assigned after a dedent': ('SyntaxError', 'cannot assign to None', 4, 5, 4, 9),
    'None assigned in an else block': ('SyntaxError', 'cannot assign to None', 4, 5, 4, 9),
    'None assigned in a class': ('SyntaxError', 'cannot assign to None', 2, 5, 2, 9),
    'None assigned two levels in': ('SyntaxError', 'cannot assign to None', 3, 9, 3, 13),
    'a generator assigned in a def': ('SyntaxError', 'cannot assign to generator expression', 2, 5, 2, 19),
    'a generator assigned after a dedent': ('SyntaxError', 'cannot assign to generator expression', 4, 5, 4, 19),
    'a generator assigned in an else block': ('SyntaxError', 'cannot assign to generator expression', 4, 5, 4, 19),
    'a generator assigned in a class': ('SyntaxError', 'cannot assign to generator expression', 2, 5, 2, 19),
    'a generator assigned two levels in': ('SyntaxError', 'cannot assign to generator expression', 3, 9, 3, 23),
    'an annotated empty tuple at the top level': ('SyntaxError', 'only single target (not tuple) can be annotated', 1, 1, 1, 3),
    'an annotated empty tuple after a semicolon': ('SyntaxError', 'only single target (not tuple) can be annotated', 1, 8, 1, 10),
    'an annotated tuple at the top level': ('SyntaxError', 'only single target (not tuple) can be annotated', 1, 1, 1, 7),
    'an annotated tuple after a semicolon': ('SyntaxError', 'only single target (not tuple) can be annotated', 1, 8, 1, 14),
    'an annotated tuple with a value at the top level': ('SyntaxError', 'only single target (not tuple) can be annotated', 1, 1, 1, 7),
    'an annotated tuple with a value after a semicolon': ('SyntaxError', 'only single target (not tuple) can be annotated', 1, 8, 1, 14),
    'an f-string assigned at the top level': ('SyntaxError', "cannot assign to f-string expression here. Maybe you meant '==' instead of '='?", 1, 1, 1, 7),
    'an f-string assigned after a semicolon': ('SyntaxError', "cannot assign to f-string expression here. Maybe you meant '==' instead of '='?", 1, 8, 1, 14),
    'an f-string augmented at the top level': ('SyntaxError', "'f-string expression' is an illegal expression for augmented assignment", 1, 1, 1, 7),
    'an f-string augmented after a semicolon': ('SyntaxError', "'f-string expression' is an illegal expression for augmented assignment", 1, 8, 1, 14),
    'a t-string assigned at the top level': ('SyntaxError', "cannot assign to t-string expression here. Maybe you meant '==' instead of '='?", 1, 1, 1, 7),
    'a t-string assigned after a semicolon': ('SyntaxError', "cannot assign to t-string expression here. Maybe you meant '==' instead of '='?", 1, 8, 1, 14),
    'True assigned at the top level': ('SyntaxError', 'cannot assign to True', 1, 1, 1, 5),
    'True assigned after a semicolon': ('SyntaxError', 'cannot assign to True', 1, 8, 1, 12),
    'None assigned at the top level': ('SyntaxError', 'cannot assign to None', 1, 1, 1, 5),
    'None assigned after a semicolon': ('SyntaxError', 'cannot assign to None', 1, 8, 1, 12),
    'a generator assigned at the top level': ('SyntaxError', 'cannot assign to generator expression', 1, 1, 1, 15),
    'a generator assigned after a semicolon': ('SyntaxError', 'cannot assign to generator expression', 1, 8, 1, 22),
    'an annotated list in a def': ('SyntaxError', 'only single target (not list) can be annotated', 2, 5, 2, 8),
    'an annotated list after a dedent': ('SyntaxError', 'only single target (not list) can be annotated', 4, 5, 4, 8),
    'an annotated empty list in a def': ('SyntaxError', 'only single target (not list) can be annotated', 2, 5, 2, 7),
    'an annotated empty list after a dedent': ('SyntaxError', 'only single target (not list) can be annotated', 4, 5, 4, 7),
    'a tuple then a name, annotated in a def': ('SyntaxError', 'only single target (not tuple) can be annotated', 2, 5, 2, 11),
    'a tuple then a name, annotated after a dedent': ('SyntaxError', 'only single target (not tuple) can be annotated', 4, 5, 4, 11),
    'an f-string deleted in a def': ('SyntaxError', 'cannot delete f-string expression', 2, 9, 2, 15),
    'an f-string deleted after a dedent': ('SyntaxError', 'cannot delete f-string expression', 4, 9, 4, 15),
    'a list comprehension assigned in a def': ('SyntaxError', "cannot assign to list comprehension here. Maybe you meant '==' instead of '='?", 2, 5, 2, 19),
    'a list comprehension assigned after a dedent': ('SyntaxError', "cannot assign to list comprehension here. Maybe you meant '==' instead of '='?", 4, 5, 4, 19),
    'a call assigned in a def': ('SyntaxError', "cannot assign to function call here. Maybe you meant '==' instead of '='?", 2, 5, 2, 8),
    'a call assigned after a dedent': ('SyntaxError', "cannot assign to function call here. Maybe you meant '==' instead of '='?", 4, 5, 4, 8),
    'a sum assigned in a def': ('SyntaxError', "cannot assign to expression here. Maybe you meant '==' instead of '='?", 2, 6, 2, 11),
    'a sum assigned after a dedent': ('SyntaxError', "cannot assign to expression here. Maybe you meant '==' instead of '='?", 4, 6, 4, 11),
    'a name annotated in a def': 'compiled',
    'a name annotated after a dedent': 'compiled',
    'an indented parenthesized target binds at run time': 1,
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
