"""A walrus in a case guard.

CPython's grammar (Grammar/python.gram, 3.14) makes a guard a named
expression:

    guard: 'if' guard=named_expression

so a walrus stands there bare, as it does in an ``if`` or ``while``
condition: ``case y if n := y + 1:`` binds ``n`` and tests it.  And
because it is a named expression, a target that is not a name is refused
by name, as in a condition: ``case y if a.b := 1:`` is the attribute.

Grail parsed the guard as a plain expression, which inherited the
statement's refusal of a walrus, so every walrus in a guard was invalid
syntax at its ``:=`` (#3451).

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


def guarded(target_and_value, pattern='y', rest=':\n  pass\n'):
    return 'match x:\n case %s if %s%s' % (pattern, target_and_value, rest)


CASES = {
    # A name: the walrus binds.
    'a name': guarded('x := 1'),
    'a name, a sum': guarded('x := y + 1'),
    'a name, a lambda': guarded('x := lambda: 1'),
    'a name, a conditional': guarded('x := 1 if a else 2'),
    'a name, in a sequence pattern': guarded('x := 1', pattern='[y]'),
    'a name, the body on the same line': guarded('x := 1', rest=': pass\n'),
    'a name, in a def': 'def f():\n match x:\n  case y if x := 1:\n   pass\n',
    'a name, after an and': guarded('a and (x := 1)'),
    'a parenthesized walrus': guarded('(x := 1)'),
    # A target that is not a name is refused by name.
    'an attribute': guarded('a.b := 1'),
    'an attribute, in a sequence pattern': guarded('a.b := 1', pattern='[y]'),
    'an attribute, in a def': 'def f():\n match x:\n  case y if a.b := 1:\n   pass\n',
    'an attribute of an attribute': guarded('a.b.c := 1'),
    'a subscript': guarded('a[0] := 1'),
    'a call': guarded('f() := 1'),
    'a number': guarded('1 := 1'),
    'None': guarded('None := 1'),
    'an ellipsis': guarded('... := 1'),
    'a tuple': guarded('(a, b) := 1'),
    'a list': guarded('[a, b] := 1'),
    'a comparison': guarded('a < b := 1'),
    'a sum': guarded('a + b := 1'),
    'a negation': guarded('-a := 1'),
    'a set': guarded('{a} := 1'),
    'a dict': guarded('{a: b} := 1'),
    'a list comprehension': guarded('[a for a in b] := 1'),
    'a generator expression': guarded('(a for a in b) := 1'),
    'an await': guarded('await a := 1'),
    'an attribute, a sum after it': guarded('a.b := y + 1'),
    # The rest of the line still has to parse.
    'a name, no colon': guarded('x := 1', rest='\n'),
    'an attribute, no colon': guarded('a.b := 1', rest='\n'),
    'a name, then a bracket': guarded('x := (', rest='\n'),
    'a name, then a list': guarded('x := [1', rest='\n'),
    'a name, a starred value': guarded('x := *a'),
    'a starred name': guarded('*a := 1'),
    'a name, then a walrus': guarded('x := 1 := 2'),
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}


def bump(v):
    match v:
        case y if n := y + 1:
            return [n, y]
        case _:
            return None


def double_first(v):
    match v:
        case [y, *_] if (d := y * 2) > 4:
            return ['big', d]
        case [y, *_] if d := y * 2:
            return ['small', d]
        case _:
            return ['none', None]


RESULTS['a walrus in a guard binds and is tested at run time'] = [
    bump(3), bump(-1), double_first([3, 0]), double_first([1]), double_first([0])]


EXPECTED = {
    'a name': 'compiled',
    'a name, a sum': 'compiled',
    'a name, a lambda': 'compiled',
    'a name, a conditional': 'compiled',
    'a name, in a sequence pattern': 'compiled',
    'a name, the body on the same line': 'compiled',
    'a name, in a def': 'compiled',
    'a name, after an and': 'compiled',
    'a parenthesized walrus': 'compiled',
    'an attribute': ('SyntaxError', 'cannot use assignment expressions with attribute', 2, 12, 2, 15),
    'an attribute, in a sequence pattern': ('SyntaxError', 'cannot use assignment expressions with attribute', 2, 14, 2, 17),
    'an attribute, in a def': ('SyntaxError', 'cannot use assignment expressions with attribute', 3, 13, 3, 16),
    'an attribute of an attribute': ('SyntaxError', 'cannot use assignment expressions with attribute', 2, 12, 2, 17),
    'a subscript': ('SyntaxError', 'cannot use assignment expressions with subscript', 2, 12, 2, 16),
    'a call': ('SyntaxError', 'cannot use assignment expressions with function call', 2, 12, 2, 15),
    'a number': ('SyntaxError', 'cannot use assignment expressions with literal', 2, 12, 2, 13),
    'None': ('SyntaxError', 'cannot use assignment expressions with None', 2, 12, 2, 16),
    'an ellipsis': ('SyntaxError', 'cannot use assignment expressions with ellipsis', 2, 12, 2, 15),
    'a tuple': ('SyntaxError', 'cannot use assignment expressions with tuple', 2, 12, 2, 18),
    'a list': ('SyntaxError', 'cannot use assignment expressions with list', 2, 12, 2, 18),
    'a comparison': ('SyntaxError', 'cannot use assignment expressions with comparison', 2, 12, 2, 17),
    'a sum': ('SyntaxError', 'cannot use assignment expressions with expression', 2, 12, 2, 17),
    'a negation': ('SyntaxError', 'cannot use assignment expressions with expression', 2, 12, 2, 14),
    'a set': ('SyntaxError', 'cannot use assignment expressions with set display', 2, 12, 2, 15),
    'a dict': ('SyntaxError', 'cannot use assignment expressions with dict literal', 2, 12, 2, 18),
    'a list comprehension': ('SyntaxError', 'cannot use assignment expressions with list comprehension', 2, 12, 2, 26),
    'a generator expression': ('SyntaxError', 'cannot use assignment expressions with generator expression', 2, 12, 2, 26),
    'an await': ('SyntaxError', 'cannot use assignment expressions with await expression', 2, 12, 2, 19),
    'an attribute, a sum after it': ('SyntaxError', 'cannot use assignment expressions with attribute', 2, 12, 2, 15),
    'a name, no colon': ('SyntaxError', "expected ':'", 2, 18, 2, 19),
    'an attribute, no colon': ('SyntaxError', 'cannot use assignment expressions with attribute', 2, 12, 2, 15),
    'a name, then a bracket': ('SyntaxError', "'(' was never closed", 2, 17, 2, 0),
    'a name, then a list': ('SyntaxError', "'[' was never closed", 2, 17, 2, 0),
    'a name, a starred value': ('SyntaxError', 'invalid syntax', 2, 17, 2, 18),
    'a starred name': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a name, then a walrus': ('SyntaxError', 'invalid syntax', 2, 19, 2, 21),
    'a walrus in a guard binds and is tested at run time': [[4, 3], None, ['big', 6], ['small', 2], ['none', None]],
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
