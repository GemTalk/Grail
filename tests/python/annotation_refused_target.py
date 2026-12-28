"""An annotated assignment whose target cannot be annotated.

CPython's grammar (Grammar/python.gram, 3.14):

    assignment:
        | NAME ':' expression ['=' annotated_rhs]
        | ('(' single_target ')' | single_subscript_attribute_target)
              ':' expression ['=' annotated_rhs]
        | ...
        | invalid_assignment
    invalid_assignment:
        | invalid_ann_assign_target ':' expression
              -> "only single target (not <list or tuple>) can be annotated"
        | star_named_expression ',' star_named_expressions* ':' expression
              -> "only single target (not tuple) can be annotated"
        | expression ':' expression
              -> "illegal target for annotation"
        | ...

The first pass reads an annotation only after a target that can have one.
After any other target it stops at the colon, and that is where the generic
error goes: ``x * a:`` and ``f(): pass`` are invalid syntax at the colon.
The second pass reads ``<target> ':' expression``, whose expression is the
longest prefix that parses, and nothing after it, the value included:
``x * a: 1 +`` and ``f(): int = pass`` name the target.  A starred target is
no expression, so no rule takes it: ``*x: int`` is invalid syntax at the
colon.

Grail parsed the annotation and the value for any target, and checked the
target only after both, so it reported where they failed, and ``*x: int``
was "illegal target for annotation" (#3424).

A line that opens with the soft keyword ``match`` is tried first as a match
statement, which reads ``"match" subject_expr ':' NEWLINE``.  Where what
follows the keyword is a subject up to the colon, that attempt read the
token after the colon, so the error is there: ``match -a: pass`` is invalid
syntax at the ``pass``.  After a semicolon no match statement is tried, so
``x = 1; match -a: pass`` is invalid syntax at the colon.

The controls keep what already agreed: a whole annotation after a target
that cannot have one, an annotation with an error of its own, the targets
that can have one, and the lines a match statement could open, which Grail
got right by reporting where the annotation failed.

Not covered: a tuple target that begins an indented line is reported at its
first element, which is #3431, so every tuple row here is at the top level.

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
    # No annotation parses: invalid syntax at the colon.
    'a product, then the end of the line': 'x * a:\n',
    'a product, then a statement': 'x * a: pass\n',
    'a product, then the end of the input': 'x * a:',
    'a product, then a comment': 'x * a:  # c\n',
    'a product, then a space before the colon': 'x * a :\n',
    'a product, then a star': 'x * a: *b\n',
    'a product, then a minus': 'x * a: -\n',
    'a product, then not': 'x * a: not\n',
    'a product, then a lambda with no body': 'x * a: lambda:\n',
    'a product, then yield': 'x * a: yield\n',
    'a product, then await': 'x * a: await\n',
    'a product, then an equals': 'x * a: = 1\n',
    'a call, then the end of the line': 'f():\n',
    'a call, then a statement': 'f(): pass\n',
    'a conditional, then a statement': 'x if y else z: pass\n',
    'a number, then a statement': '1: pass\n',
    'a string, then a statement': '"s": pass\n',
    'None, then a statement': 'None: pass\n',
    'a tuple, then the end of the line': 'x, y:\n',
    'a tuple, then a statement': 'x, y: pass\n',
    'a parenthesized tuple, then a statement': '(x, y): pass\n',
    'a list, then a statement': '[x]: pass\n',
    'a list of two, then a statement': '[x, y]: pass\n',
    'a starred tuple, then a statement': '*x, y: pass\n',
    'a star, then an annotation': '*x: int\n',
    'a star, then a statement': '*x: pass\n',
    'a product in a def': 'def f():\n    x * a:\n',
    'a call in a def, then a statement': 'def f():\n    f(): pass\n',
    'a product after a dedent': 'if 1:\n    if 2:\n        pass\n    x * a:\n',
    'a product after a semicolon': 'x = 1; x * a:\n',
    'a product led by match after a semicolon': 'x = 1; match -a: pass\n',
    'a product of an attribute of match': 'match.x * a: pass\n',

    # A prefix of the annotation parses: the target is named.
    'a product, then a sum with no right side': 'x * a: 1 +\n',
    'a product, then an equals with no value': 'x * a: int =\n',
    'a product, then a bad value': 'x * a: int = 1 +\n',
    'a call, then a statement as the value': 'f(): int = pass\n',
    'a product, then a lambda with a bad body': 'x * a: lambda: 1 +\n',
    'a tuple, then a sum with no right side': 'x, y: 1 +\n',
    'a list, then a sum with no right side': '[x]: 1 +\n',
    'a parenthesized tuple, then a sum with no right side': '(x, y): 1 +\n',
    'a product in a def, then a bad value': 'def f():\n    x * a: int = 1 +\n',

    # Controls.
    'a product, then an annotation': 'x * a: int\n',
    'a tuple, then an annotation': 'x, y: int\n',
    'a doubly parenthesized tuple, then an annotation': '((x, y)): int\n',
    'a starred tuple, then an annotation': '*x, y: int\n',
    'a product, then two names': 'x * a: a b\n',
    'a product, then a tuple': 'x * a: 1, 2\n',
    'a product, then a second colon': 'x * a: int: str\n',
    'a product, then a conditional with no else': 'x * a: 1 if 2\n',
    'a product, then a call with a missing comma': 'x * a: f(a b)\n',
    'a product, then a closing bracket': 'x * a: )\n',
    'a product assigned, then a colon': 'x * a = 1:\n',
    'a name, then a statement': 'x: pass\n',
    'an attribute, then a statement': 'x.y: pass\n',
    'a parenthesized name, then a statement': '(x): pass\n',
    'a subscript, then a statement': 'x[0]: pass\n',
    'a name, then a bad value': 'x: int = 1 +\n',
    'a name, then a second colon': 'x: int:\n',
    'a name annotated': 'x: int\n',
    'an attribute annotated with a value': 'x.y: int = 1\n',
    'a subscript annotated in a def': 'def f():\n    x[0]: int\n',
    'a line a match statement could open': 'match -a: pass\n',
    'a line a match statement could open, in brackets': 'match (a): pass\n',
    'a line a match statement could open, starred': 'match *a, b: pass\n',
    'a line a match statement could open, then a star': 'match -a: *b\n',
    'a line a match statement could open, in a def': 'def f():\n    match -a: pass\n',
    'a line a match statement could open, then an annotation': 'match -a: int\n',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}


class Box:
    pass


def annotated():
    box = Box()
    items = [0]
    n: int = 1
    box.y: str = 'b'
    items[0]: int = 3
    (m): int = 4
    return [n, box.y, items, m]


RESULTS['annotated targets that can have one bind at run time'] = annotated()


EXPECTED = {
    'a product, then the end of the line': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'a product, then a statement': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'a product, then the end of the input': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'a product, then a comment': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'a product, then a space before the colon': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a product, then a star': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'a product, then a minus': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'a product, then not': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'a product, then a lambda with no body': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'a product, then yield': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'a product, then await': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'a product, then an equals': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'a call, then the end of the line': ('SyntaxError', 'invalid syntax', 1, 4, 1, 5),
    'a call, then a statement': ('SyntaxError', 'invalid syntax', 1, 4, 1, 5),
    'a conditional, then a statement': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'a number, then a statement': ('SyntaxError', 'invalid syntax', 1, 2, 1, 3),
    'a string, then a statement': ('SyntaxError', 'invalid syntax', 1, 4, 1, 5),
    'None, then a statement': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'a tuple, then the end of the line': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'a tuple, then a statement': ('SyntaxError', 'invalid syntax', 1, 5, 1, 6),
    'a parenthesized tuple, then a statement': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a list, then a statement': ('SyntaxError', 'invalid syntax', 1, 4, 1, 5),
    'a list of two, then a statement': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a starred tuple, then a statement': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'a star, then an annotation': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    'a star, then a statement': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    'a product in a def': ('SyntaxError', 'invalid syntax', 2, 10, 2, 11),
    'a call in a def, then a statement': ('SyntaxError', 'invalid syntax', 2, 8, 2, 9),
    'a product after a dedent': ('SyntaxError', 'invalid syntax', 4, 10, 4, 11),
    'a product after a semicolon': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'a product led by match after a semicolon': ('SyntaxError', 'invalid syntax', 1, 16, 1, 17),
    'a product of an attribute of match': ('SyntaxError', 'invalid syntax', 1, 12, 1, 13),
    'a product, then a sum with no right side': ('SyntaxError', 'illegal target for annotation', 1, 1, 1, 6),
    'a product, then an equals with no value': ('SyntaxError', 'illegal target for annotation', 1, 1, 1, 6),
    'a product, then a bad value': ('SyntaxError', 'illegal target for annotation', 1, 1, 1, 6),
    'a call, then a statement as the value': ('SyntaxError', 'illegal target for annotation', 1, 1, 1, 4),
    'a product, then a lambda with a bad body': ('SyntaxError', 'illegal target for annotation', 1, 1, 1, 6),
    'a tuple, then a sum with no right side': ('SyntaxError', 'only single target (not tuple) can be annotated', 1, 1, 1, 2),
    'a list, then a sum with no right side': ('SyntaxError', 'only single target (not list) can be annotated', 1, 1, 1, 4),
    'a parenthesized tuple, then a sum with no right side': ('SyntaxError', 'only single target (not tuple) can be annotated', 1, 1, 1, 7),
    'a product in a def, then a bad value': ('SyntaxError', 'illegal target for annotation', 2, 5, 2, 10),
    'a product, then an annotation': ('SyntaxError', 'illegal target for annotation', 1, 1, 1, 6),
    'a tuple, then an annotation': ('SyntaxError', 'only single target (not tuple) can be annotated', 1, 1, 1, 2),
    'a doubly parenthesized tuple, then an annotation': ('SyntaxError', 'only single target (not tuple) can be annotated', 1, 2, 1, 8),
    'a starred tuple, then an annotation': ('SyntaxError', 'only single target (not tuple) can be annotated', 1, 1, 1, 3),
    'a product, then two names': ('SyntaxError', 'illegal target for annotation', 1, 1, 1, 6),
    'a product, then a tuple': ('SyntaxError', 'illegal target for annotation', 1, 1, 1, 6),
    'a product, then a second colon': ('SyntaxError', 'illegal target for annotation', 1, 1, 1, 6),
    'a product, then a conditional with no else': ('SyntaxError', "expected 'else' after 'if' expression", 1, 8, 1, 14),
    'a product, then a call with a missing comma': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13),
    'a product, then a closing bracket': ('SyntaxError', "unmatched ')'", 1, 8, 1, 8),
    'a product assigned, then a colon': ('SyntaxError', "cannot assign to expression here. Maybe you meant '==' instead of '='?", 1, 1, 1, 6),
    'a name, then a statement': ('SyntaxError', 'invalid syntax', 1, 4, 1, 8),
    'an attribute, then a statement': ('SyntaxError', 'invalid syntax', 1, 6, 1, 10),
    'a parenthesized name, then a statement': ('SyntaxError', 'invalid syntax', 1, 6, 1, 10),
    'a subscript, then a statement': ('SyntaxError', 'invalid syntax', 1, 7, 1, 11),
    'a name, then a bad value': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'a name, then a second colon': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a name annotated': 'compiled',
    'an attribute annotated with a value': 'compiled',
    'a subscript annotated in a def': 'compiled',
    'a line a match statement could open': ('SyntaxError', 'invalid syntax', 1, 11, 1, 15),
    'a line a match statement could open, in brackets': ('SyntaxError', 'invalid syntax', 1, 12, 1, 16),
    'a line a match statement could open, starred': ('SyntaxError', 'invalid syntax', 1, 14, 1, 18),
    'a line a match statement could open, then a star': ('SyntaxError', 'invalid syntax', 1, 11, 1, 12),
    'a line a match statement could open, in a def': ('SyntaxError', 'invalid syntax', 2, 15, 2, 19),
    'a line a match statement could open, then an annotation': ('SyntaxError', 'illegal target for annotation', 1, 1, 1, 9),
    'annotated targets that can have one bind at run time': [1, 'b', [3], 4],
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
