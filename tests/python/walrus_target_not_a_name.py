"""A walrus whose target is not a name.

CPython's grammar (Grammar/python.gram, 3.14) reads a walrus in two rules:

    assignment_expression:
        | NAME ':=' ~ expression
    invalid_named_expression:      (error pass only)
        | a=expression ':=' expression
              -> "cannot use assignment expressions with <kind of a>"

and only where a named expression stands.  So which error a walrus gets
depends on where it is:

- In brackets, a condition and a match subject, any target is read, and
  one that is not a name is refused by name, once an expression follows the
  ``:=``: ``(a.b := 1)`` is the attribute.  With nothing after it
  (``(a.b :=)``, ``(a.b := *a)``) no rule takes it, and the error is the
  generic one at the ``:=``.  The value is parsed before the error is
  raised, so the value's own errors come first: ``(a.b := 1 2)`` is the
  missing comma.
- A call's positional argument and a generator expression's element are
  ``assignment_expression | expression !':='``: the target is a NAME token
  or nothing, so ``f(a.b := 1)`` and ``f((x) := 1)`` are invalid syntax at
  the ``:=``.
- A conditional's ``else`` part and a lambda's body are ``expression``,
  which takes no walrus: ``x = (lambda: 1 := 1)`` is the lambda and
  ``x = (a if b else c := 1)`` the conditional expression, read as the
  whole.
- At a statement's head a walrus is reached only through
  invalid_assignment, whose items are named expressions: ``a.b := 1`` is the
  attribute and ``(a, b) := 1`` the tuple, where a bare ``x := 1`` is
  invalid syntax at its ``:=``.

How far the error pass read decides whether a bracket the source never
closes is reported instead.  The refusal reads the value, so ``x = (a.b :=
1`` meets the end of the input and the bracket is the error, where
``f(a.b := (`` and ``x = x := (`` stop at the ``:=``.  But a refusal is read
only by the error pass with its rules on, and only where it parses the
tokens afresh: the operand of invalid_legacy_expression after a single name
has been parsed with the rules off first, and memoized, so ``x = a {1: [y.z
:= 1`` is invalid syntax at the brace.  ``x = a {[y.z := 1`` is the bracket:
invalid_comprehension, after the primary ``a``, reads the list afresh.
The same memo hides a display's own comprehension after a second name:
``x = a b {c, d for x in y`` is invalid syntax at the ``b``.  After a soft
keyword invalid_expression parses nothing, and nothing is memoized:
``case{y.z := 1`` is the bracket.

A line that the soft keyword ``match`` opens is read as a match statement
first, whatever follows: ``match(y.z := 1)`` is the attribute, as its
subject, where the call would make it invalid syntax at the ``:=``.

Grail refused every target that was not a name by name, wherever a walrus
stood, and never read what followed the ``:=`` (#3255).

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
    # At a statement's head, a target that is not a name is refused by name.
    'head: a tuple': '(a, b) := 1\n',
    'head: a list': '[a, b] := 1\n',
    'head: an attribute': 'a.b := 1\n',
    'head: a subscript': 'a[0] := 1\n',
    'head: a call': 'f() := 1\n',
    'head: a number': '1 := 1\n',
    'head: a sum': 'a + b := 1\n',
    'head: a comparison': 'a < b := 1\n',
    'head: a parenthesized name': '(x) := 1\n',
    'head: after a semicolon': 'x = 1; a.b := 1\n',
    'head: in a def': 'def f():\n    a.b := 1\n',
    'head: a tuple after a name and a comma': 'y, (a, b) := 1\n',
    'head: a tuple after a walrus': 'x := 1, (a, b) := 2\n',
    'head: an attribute, the value cut short': 'a.b := 1 +\n',
    'head: an attribute, a walrus after it': 'a.b := y := 2\n',
    'head: an attribute, an equals after it': 'a.b := 1 = 2\n',
    'head: a conditional': 'a if b else c := 1\n',
    'head: a lambda': 'lambda: 1 := 1\n',
    'head: a lambda whose body is a conditional': 'lambda: a if b else c := 1\n',
    # Controls at the head: a name is the generic error at its ``:=``.
    'head: a name': 'x := 1\n',
    'head: a name, the value cut short': 'x := 1 +\n',
    'head: a starred name': '*a := 1\n',
    'head: a tuple with no value': '(a, b) :=\n',
    'head: a starred name after a walrus': 'x := 1, *a := 2\n',
    'head: a name after a name and a comma': 'a, b := 1\n',
    # A call's argument takes a NAME token or nothing.
    'call: an attribute': 'f(a.b := 1)\n',
    'call: a tuple': 'f((a, b) := 1)\n',
    'call: a parenthesized name': 'f((x) := 1)\n',
    'call: an attribute after an argument': 'f(y, a.b := 1)\n',
    'class bases: an attribute': 'class C(a.b := 1): pass\n',
    'generator argument: an attribute': 'f(a.b := 1 for y in z)\n',
    'call: a name': 'f(x := 1)\n',
    # A conditional's else part and a lambda's body take no walrus.
    'brackets: a conditional': 'x = (a if b else c := 1)\n',
    'brackets: a lambda': 'x = (lambda: 1 := 1)\n',
    'brackets: a lambda in a conditional': 'x = (a if b else lambda: c := 1)\n',
    'brackets: a conditional in a lambda': 'x = (lambda: a if b else c := 1)\n',
    'assignment: a conditional': 'x = a if b else c := 1\n',
    'assignment: a lambda': 'x = lambda: 1 := 1\n',
    'brackets: a lambda in a walrus value': 'x = (x := lambda: y := 1)\n',
    'condition: a conditional': 'if a if b else c := 1: pass\n',
    'return: a lambda': 'def f():\n    return lambda: a.b := 1\n',
    # The rule needs an expression after the ``:=``.
    'brackets: nothing after it': 'x = (a.b :=)\n',
    'brackets: a star after it': 'x = (a.b := *a)\n',
    'brackets: a value cut short': 'x = (a.b := 1 +)\n',
    'brackets: two values side by side': 'x = (a.b := 1 2)\n',
    'condition: a colon after it': 'if a.b :=: pass\n',
    'brackets: a bare not after it': 'x = (a.b := not)\n',
    # A group makes no node: the name inside it.
    'brackets: a parenthesized name': 'x = ((x) := 1)\n',
    'condition: a parenthesized name': 'if (x) := 1: pass\n',
    'list: a parenthesized name': '[(x) := 1]\n',
    # A bracket never closed: the refusal reads the value.
    'assignment: a walrus, then a bracket': 'x = x := (\n',
    'keyword argument: a walrus, then a bracket': 'f(k=x := (\n',
    'return: a walrus, then a bracket': 'def f():\n    return x := (\n',
    'call: an attribute, then a bracket': 'f(a.b := (\n',
    'head: a walrus, then a bracket': 'x := (\n',
    'head: a tuple, then a bracket': '(a, b) := (\n',
    'brackets: an attribute, then a call': 'x = (a.b := 1 (\n',
    'call: a name, then a bracket': 'f(x := (\n',
    'brackets: an attribute, then the end': 'x = (a.b := 1\n',
    'brackets: an attribute, then a later line': 'x = (a.b := 1\n2\n',
    # The operand after a single name was parsed with the rules off first.
    'a dict value after a name': 'x = a {1: [y.z := 1\n',
    'a dict value after a condition': 'if z{1: [y.z := 1\n',
    'a dict value after a name in brackets': 'x = (a {1: [y.z := 1\n',
    'a dict value in a guard': 'match x:\n case y if z{1: [y.z := 1\n',
    'a list in a set after three names': 'x = a b c {[y.z := 1\n',
    'a list in a set after a name': 'x = a {[y.z := 1\n',
    'a list in a set after a name in a call': 'f(a {[y.z := 1\n',
    'a list in a set after a number': 'x = 1 {[y.z := 1\n',
    'a list in a set after an attribute': 'x = a.b {[y.z := 1\n',
    'a list after a call': 'x = a ([y.z := 1\n',
    'a set after a condition': 'if z{y.z := 1\n',
    'a set in a guard': 'match x:\n case y if z{y.z := 1\n',
    # After a soft keyword nothing was parsed with the rules off first.
    'a set after case': 'case{y.z := 1\n',
    'a dict value after case': 'case {1: [y.z := 1\n',
    'a list in a call after case': 'case e([y.z := 1\n',
    'a set after case in an assignment': 'x = case{y.z := 1\n',
    # The same memo hides a display's comprehension after a second name.
    'a set comprehension after two names': 'x = a b {c, d for x in y\n',
    'a list comprehension after two names': 'x = a b [c, d for x in y\n',
    'a set comprehension after three names': 'x = a b c {d, e for x in y\n',
    'a starred set comprehension after two names': 'x = a b {*c for x in y\n',
    'a starred generator after two names': 'x = a b (*c for x in y\n',
    'a set comprehension after a name': 'x = a {c, d for x in y\n',
    'a one-item set comprehension after two names': 'x = a b {c for x in y\n',
    # A line that match opens is read as a match statement first.
    'match: a call': 'match(y.z := 1)\n',
    'match: a group': 'match (y.z := 1)\n',
    'match: a call, then the end': 'match(y.z := 1\n',
    'match: a call, then a later line': 'match(y.z := 1\n2\n',
    'match: two values side by side': 'match(y.z := 1 2)\n',
    'match: a tuple': 'match(y.z := 1, 2)\n',
    'match: a set': 'match {y.z := 1}\n',
    'match: a negation': 'match - y.z := 1\n',
    'match: an attribute': 'match y.z := 1\n',
    'match: an attribute after a comma': 'match x, y.z := 1\n',
    'match: a list': 'match[0] := 1\n',
    'match: a lambda': 'match(lambda: 1 := 1)\n',
    'match: a parenthesized attribute': 'match((y.z) := 1)\n',
    'match: a conditional': 'match(x if y else z := 1)\n',
    'match: a list in a set after a name': 'match a {[y.z := 1\n',
    'match: a name, then the end': 'match(x := 1\n',
    'match: an argument and a walrus': 'match(a, b := 1)\n',
    'match: a method call': 'match.a(y.z := 1)\n',
    'match: an assignment': 'match = (y.z := 1)\n',
    'match: a walrus in a call': 'match(f(y.z := 1))\n',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}


def keep(x):
    return x


def subject(v):
    match (w := v * 2):
        case 4:
            return ['four', w]
        case _:
            return ['other', w]


RESULTS['a walrus in a call and a match subject binds at run time'] = [
    keep(n := 3), n, subject(2), subject(5)]


EXPECTED = {
    'head: a tuple': ('SyntaxError', 'cannot use assignment expressions with tuple', 1, 1, 1, 7),
    'head: a list': ('SyntaxError', 'cannot use assignment expressions with list', 1, 1, 1, 7),
    'head: an attribute': ('SyntaxError', 'cannot use assignment expressions with attribute', 1, 1, 1, 4),
    'head: a subscript': ('SyntaxError', 'cannot use assignment expressions with subscript', 1, 1, 1, 5),
    'head: a call': ('SyntaxError', 'cannot use assignment expressions with function call', 1, 1, 1, 4),
    'head: a number': ('SyntaxError', 'cannot use assignment expressions with literal', 1, 1, 1, 2),
    'head: a sum': ('SyntaxError', 'cannot use assignment expressions with expression', 1, 1, 1, 6),
    'head: a comparison': ('SyntaxError', 'cannot use assignment expressions with comparison', 1, 1, 1, 6),
    'head: a parenthesized name': ('SyntaxError', 'cannot use assignment expressions with name', 1, 2, 1, 3),
    'head: after a semicolon': ('SyntaxError', 'cannot use assignment expressions with attribute', 1, 8, 1, 11),
    'head: in a def': ('SyntaxError', 'cannot use assignment expressions with attribute', 2, 5, 2, 8),
    'head: a tuple after a name and a comma': ('SyntaxError', 'cannot use assignment expressions with tuple', 1, 4, 1, 10),
    'head: a tuple after a walrus': ('SyntaxError', 'cannot use assignment expressions with tuple', 1, 9, 1, 15),
    'head: an attribute, the value cut short': ('SyntaxError', 'cannot use assignment expressions with attribute', 1, 1, 1, 4),
    'head: an attribute, a walrus after it': ('SyntaxError', 'cannot use assignment expressions with attribute', 1, 1, 1, 4),
    'head: an attribute, an equals after it': ('SyntaxError', 'cannot use assignment expressions with attribute', 1, 1, 1, 4),
    'head: a conditional': ('SyntaxError', 'cannot use assignment expressions with conditional expression', 1, 1, 1, 14),
    'head: a lambda': ('SyntaxError', 'cannot use assignment expressions with lambda', 1, 1, 1, 10),
    'head: a lambda whose body is a conditional': ('SyntaxError', 'cannot use assignment expressions with lambda', 1, 1, 1, 22),
    'head: a name': ('SyntaxError', 'invalid syntax', 1, 3, 1, 5),
    'head: a name, the value cut short': ('SyntaxError', 'invalid syntax', 1, 3, 1, 5),
    'head: a starred name': ('SyntaxError', 'invalid syntax', 1, 4, 1, 6),
    'head: a tuple with no value': ('SyntaxError', 'invalid syntax', 1, 8, 1, 10),
    'head: a starred name after a walrus': ('SyntaxError', 'invalid syntax', 1, 3, 1, 5),
    'head: a name after a name and a comma': ('SyntaxError', 'invalid syntax', 1, 6, 1, 8),
    'call: an attribute': ('SyntaxError', 'invalid syntax', 1, 7, 1, 9),
    'call: a tuple': ('SyntaxError', 'invalid syntax', 1, 10, 1, 12),
    'call: a parenthesized name': ('SyntaxError', 'invalid syntax', 1, 7, 1, 9),
    'call: an attribute after an argument': ('SyntaxError', 'invalid syntax', 1, 10, 1, 12),
    'class bases: an attribute': ('SyntaxError', 'invalid syntax', 1, 13, 1, 15),
    'generator argument: an attribute': ('SyntaxError', 'invalid syntax', 1, 7, 1, 9),
    'call: a name': 'compiled',
    'brackets: a conditional': ('SyntaxError', 'cannot use assignment expressions with conditional expression', 1, 6, 1, 19),
    'brackets: a lambda': ('SyntaxError', 'cannot use assignment expressions with lambda', 1, 6, 1, 15),
    'brackets: a lambda in a conditional': ('SyntaxError', 'cannot use assignment expressions with conditional expression', 1, 6, 1, 27),
    'brackets: a conditional in a lambda': ('SyntaxError', 'cannot use assignment expressions with lambda', 1, 6, 1, 27),
    'assignment: a conditional': ('SyntaxError', 'invalid syntax', 1, 19, 1, 21),
    'assignment: a lambda': ('SyntaxError', 'invalid syntax', 1, 15, 1, 17),
    'brackets: a lambda in a walrus value': ('SyntaxError', 'invalid syntax', 1, 21, 1, 23),
    'condition: a conditional': ('SyntaxError', 'cannot use assignment expressions with conditional expression', 1, 4, 1, 17),
    'return: a lambda': ('SyntaxError', 'invalid syntax', 2, 24, 2, 26),
    'brackets: nothing after it': ('SyntaxError', 'invalid syntax', 1, 10, 1, 12),
    'brackets: a star after it': ('SyntaxError', 'invalid syntax', 1, 10, 1, 12),
    'brackets: a value cut short': ('SyntaxError', 'cannot use assignment expressions with attribute', 1, 6, 1, 9),
    'brackets: two values side by side': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 13, 1, 16),
    'condition: a colon after it': ('SyntaxError', 'invalid syntax', 1, 8, 1, 10),
    'brackets: a bare not after it': ('SyntaxError', 'invalid syntax', 1, 10, 1, 12),
    'brackets: a parenthesized name': ('SyntaxError', 'cannot use assignment expressions with name', 1, 7, 1, 8),
    'condition: a parenthesized name': ('SyntaxError', 'cannot use assignment expressions with name', 1, 5, 1, 6),
    'list: a parenthesized name': ('SyntaxError', 'cannot use assignment expressions with name', 1, 3, 1, 4),
    'assignment: a walrus, then a bracket': ('SyntaxError', 'invalid syntax', 1, 7, 1, 9),
    'keyword argument: a walrus, then a bracket': ('SyntaxError', 'invalid syntax', 1, 7, 1, 9),
    'return: a walrus, then a bracket': ('SyntaxError', 'invalid syntax', 2, 14, 2, 16),
    'call: an attribute, then a bracket': ('SyntaxError', 'invalid syntax', 1, 7, 1, 9),
    'head: a walrus, then a bracket': ('SyntaxError', "'(' was never closed", 1, 6, 1, 0),
    'head: a tuple, then a bracket': ('SyntaxError', "'(' was never closed", 1, 11, 1, 0),
    'brackets: an attribute, then a call': ('SyntaxError', "'(' was never closed", 1, 15, 1, 0),
    'call: a name, then a bracket': ('SyntaxError', "'(' was never closed", 1, 8, 1, 0),
    'brackets: an attribute, then the end': ('SyntaxError', "'(' was never closed", 1, 5, 1, 0),
    'brackets: an attribute, then a later line': ('SyntaxError', "'(' was never closed", 1, 5, 1, 0),
    'a dict value after a name': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a dict value after a condition': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'a dict value after a name in brackets': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'a dict value in a guard': ('SyntaxError', 'invalid syntax', 2, 13, 2, 14),
    'a list in a set after three names': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a list in a set after a name': ('SyntaxError', "'[' was never closed", 1, 8, 1, 0),
    'a list in a set after a name in a call': ('SyntaxError', "'[' was never closed", 1, 6, 1, 0),
    'a list in a set after a number': ('SyntaxError', "'[' was never closed", 1, 8, 1, 0),
    'a list in a set after an attribute': ('SyntaxError', "'[' was never closed", 1, 10, 1, 0),
    'a list after a call': ('SyntaxError', "'[' was never closed", 1, 8, 1, 0),
    'a set after a condition': ('SyntaxError', "'{' was never closed", 1, 5, 1, 0),
    'a set in a guard': ('SyntaxError', "'{' was never closed", 2, 13, 2, 0),
    'a set after case': ('SyntaxError', "'{' was never closed", 1, 5, 1, 0),
    'a dict value after case': ('SyntaxError', "'[' was never closed", 1, 10, 1, 0),
    'a list in a call after case': ('SyntaxError', "'[' was never closed", 1, 8, 1, 0),
    'a set after case in an assignment': ('SyntaxError', "'{' was never closed", 1, 9, 1, 0),
    'a set comprehension after two names': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a list comprehension after two names': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a set comprehension after three names': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a starred set comprehension after two names': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a starred generator after two names': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a set comprehension after a name': ('SyntaxError', "'{' was never closed", 1, 7, 1, 0),
    'a one-item set comprehension after two names': ('SyntaxError', "'{' was never closed", 1, 9, 1, 0),
    'match: a call': ('SyntaxError', 'cannot use assignment expressions with attribute', 1, 7, 1, 10),
    'match: a group': ('SyntaxError', 'cannot use assignment expressions with attribute', 1, 8, 1, 11),
    'match: a call, then the end': ('SyntaxError', "'(' was never closed", 1, 6, 1, 0),
    'match: a call, then a later line': ('SyntaxError', "'(' was never closed", 1, 6, 1, 0),
    'match: two values side by side': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 14, 1, 17),
    'match: a tuple': ('SyntaxError', 'cannot use assignment expressions with attribute', 1, 7, 1, 10),
    'match: a set': ('SyntaxError', 'cannot use assignment expressions with attribute', 1, 8, 1, 11),
    'match: a negation': ('SyntaxError', 'cannot use assignment expressions with expression', 1, 7, 1, 12),
    'match: an attribute': ('SyntaxError', 'cannot use assignment expressions with attribute', 1, 7, 1, 10),
    'match: an attribute after a comma': ('SyntaxError', 'cannot use assignment expressions with attribute', 1, 10, 1, 13),
    'match: a list': ('SyntaxError', 'cannot use assignment expressions with list', 1, 6, 1, 9),
    'match: a lambda': ('SyntaxError', 'cannot use assignment expressions with lambda', 1, 7, 1, 16),
    'match: a parenthesized attribute': ('SyntaxError', 'cannot use assignment expressions with attribute', 1, 8, 1, 11),
    'match: a conditional': ('SyntaxError', 'cannot use assignment expressions with conditional expression', 1, 7, 1, 20),
    'match: a list in a set after a name': ('SyntaxError', "'[' was never closed", 1, 10, 1, 0),
    'match: a name, then the end': ('SyntaxError', "'(' was never closed", 1, 6, 1, 0),
    'match: an argument and a walrus': 'compiled',
    'match: a method call': ('SyntaxError', 'invalid syntax', 1, 13, 1, 15),
    'match: an assignment': ('SyntaxError', 'cannot use assignment expressions with attribute', 1, 10, 1, 13),
    'match: a walrus in a call': ('SyntaxError', 'invalid syntax', 1, 13, 1, 15),
    'a walrus in a call and a match subject binds at run time': [3, 3, ['four', 4], ['other', 10]],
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
