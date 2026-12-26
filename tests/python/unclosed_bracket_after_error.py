"""An unclosed bracket is reported only where CPython's parse reads that far.

CPython's lexer reports "'(' was never closed" in two places
(Parser/pegen_errors.c): when the parser asks for the token at the end of the
input while a bracket is open, and, after any other syntax error, when the
last token the parser read is on a later line than the innermost open
bracket.  Otherwise the earlier error stands: ``x = = (`` is invalid syntax at
the second ``=``, and ``(\\nx = = 1`` is the bracket.  Grail's tokenizer
reported every unclosed bracket before the parse began, so the earlier error
was never seen (#3244).

How far CPython reads depends on its error pass, whose rules parse on past a
failure: the expression beside an expression's head (invalid_expression),
what follows ``=`` where a named expression stands, the target after ``as``,
the operand of a ``*`` where the grammar takes an expression, a conditional
with no else, a ``{`` after any primary, which invalid_comprehension takes to
open a comprehension, and a pass, break or continue where an expression is
due, after which invalid_expression reads on for an ``if``.  So ``class C {``
is invalid syntax, and ``[*a {`` and ``a[pass`` are the bracket.

Errors that CPython raises only after the parse, as a duplicate argument,
still give way to the bracket, though Grail raises them while parsing (#3254).

A def's return annotation is parsed before the colon after it is checked, so
how far that parse reads decides, not the colon's "expected ':'": ``def f()
-> a[: pass`` is the bracket, and ``def f() -> a + : [`` is the colon.

Three cases are left out.  ``x = yield = (`` is "assignment to yield
expression not possible" in CPython, whose rule raises it before reading on;
Grail reports the bracket there, as it does after any message whose rule it
does not follow.  ``f(x for x in *y {`` is invalid syntax at the ``*``,
which Grail accepts (#3257).  And ``with (a as pass`` is the bracket in
CPython, whose first pass fails at the ``pass``; Grail's fails at the ``as``
before it, as it does with the bracket closed (#3220), so it says invalid
syntax there.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def error_of(src):
    try:
        compile(src, '?', 'exec')
        return 'compiled'
    except SyntaxError as e:
        return (e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)


CASES = {
    # An earlier error stands: CPython's parse stops before the end.
    'a second equals sign': 'x = = (\n',
    'a second equals sign before a list': 'x = = [\n',
    'an operator with no operand': '1 +* (\n',
    'a missing comma, then a call': 'f(a b) (\n',
    'a dangling dot in an import': 'import a.b. (\n',
    'a colon opening a parameter list': 'def f(:\n',
    'a colon opening a class base list': 'class C(:\n',
    'a second equals sign inside the bracket': '(x = = 1\n',
    'a bracket after try': 'try (\n',
    'a bracket after break': 'break (\n',
    'a name after a comprehension': 'f(x for x in y z\n',
    'a missing comma inside the bracket': 'x = (a b c\n',
    # ... on an earlier line than the bracket.
    'an error on the line before': 'x = = 1\ny = (\n',
    'a missing colon on the line before': 'if x\n  pass\ny = (\n',
    "the '==' hint on the line before": 'if x = 1:\n  pass\ny = (\n',
    'a bare not on the line before': 'x = a not\ny = (\n',
    # ... where nothing reads past the brace.
    'a brace after a class name': 'class C {\n',
    'a brace after a class base list': 'class C(B) {\n',
    'a brace after an empty base list': 'class A() {\n',
    'a brace after an import': 'import a {\n',
    'a brace after a from import': 'from a import b {\n',
    'a brace after a lambda parameter': 'lambda x {\n',
    'a brace after a starred parameter': 'def f(*a {\n',
    'a closed brace after a double-starred item': '{**a {}\n',
    'a closed brace after a comprehension iterable': 'f(x for x in y {}\n',
    "a closed brace after the '==' hint": 'if x = 1 {}\n',
    "a brace and a colon after the '==' hint": 'if x = 1 {:\n',
    "a brace and a for after the '==' hint": 'if x = 1 {b for\n',
    'a brace and a for after a later starred item': '[1, *a {b for\n',
    # ... where nothing reads the expression beside it.
    "a call after the '==' hint": 'if x = 1 f(\n',
    'an equals sign in an assert': 'assert x = 1 (\n',
    'an equals sign in a for iterable': 'for x in y = 1 (\n',
    'an equals sign in a with item': 'with x = 1 (\n',
    'an equals sign in a comprehension condition': 'x = [y for y in z if x = 1 (\n',
    'a call beside a later starred item': '[1, *a f(\n',
    'a call beside a starred assignment value': 'x = *a f(\n',
    'a call beside a double-starred dict item': '{**a f(\n',
    'a call beside a starred parameter': 'def f(*a f(\n',
    'a call beside a comprehension iterable': 'f(x for x in y f(\n',
    # ... where nothing reads past a pass, break or continue.
    'a pass after an operator': '(a + pass\n',
    'a pass after an attribute': '(a.b pass\n',
    'a pass beside a number': 'x = 1 2 (pass\n',
    'a pass in a parameter list': 'def f(a, pass\n',
    'a pass in a lambda parameter list': 'f(lambda x, pass\n',
    'a pass in an import list': 'from a import (b, pass\n',
    'a pass in a comprehension condition': '[a for a in b if pass\n',
    'a pass after a later starred item': 'x = [a, *pass\n',
    'a pass after a double-starred dict item': '{a: b, **pass\n',
    'a pass, then a name': 'a[pass x\n',
    'a for after a slice': 'a[b:c for\n',
    'a name after a for in a subscript': 'a[b for x in y z\n',
    'a for after two tuple items': '(a, b for\n',
    'a for after two with items': 'with (a, b for\n',
    'a for after a dict item and a key': '{a: b, c: d for\n',
    # The bracket: CPython's parse reads to the end.
    'nothing earlier': 'x = (1, 2\n',
    'an error on a later line than the bracket': '(\nx = = 1\n',
    'the expression beside a number': 'x = 1 2 (\n',
    'three names side by side': 'a b c {\n',
    'a bracket after a bare not': 'x = a not (\n',
    "a call after an equals sign in a condition": 'if x = 1 (\n',
    'a brace after a walrus': 'x := 1 {\n',
    'a brace after as': 'with a as b {\n',
    'a brace after a match subject': 'match x {\n',
    'a brace after a starred item': '[*a {\n',
    'a brace after a double-starred item': '{**a {\n',
    'a brace after a comprehension iterable': 'f(x for x in y {\n',
    'a brace after a comprehension condition': 'f(x for x in y if z {\n',
    "a brace after the '==' hint": 'if x = 1 {\n',
    'a brace, then two items': '[*a {b, c\n',
    'a brace, then a starred item': '[*a {*b\n',
    'a call beside a starred first item': '[*a f(\n',
    'a call beside a starred argument': 'f(1, *a g(\n',
    'a call beside a double-starred argument': 'f(**a g(\n',
    'a call beside a starred subscript': 'a[1, *b f(\n',
    'a call beside a starred group item': '(*a f(\n',
    'an or after a starred item': '[*a or b f(\n',
    'a product as a starred item': '[*a * b f(\n',
    'a conditional with no else after a starred item': 'x = [*a if b {\n',
    'a nested conditional with no else': '[*a if b else c if d {\n',
    'a pass in a subscript': 'a[pass\n',
    'a pass after a slice colon': 'def f() -> a[: pass\n',
    'a pass after a name in a call': 'f(a pass\n',
    'a pass after a comma': 'f(a, pass\n',
    'a pass as a dict value': '{a: pass\n',
    'a pass as a lambda body': 'f(lambda: pass\n',
    'a pass as a keyword argument': 'f(x=pass\n',
    'a pass as a default': 'def f(a=pass\n',
    'a pass as a comprehension target': '[a for pass\n',
    'a pass as a starred argument': 'f(*pass\n',
    'a pass in a call after an equals sign in a condition': 'if x = 1 (pass\n',
    'a break and an if': 'a[break if b\n',
    'a continue and a whole conditional': 'a[continue if b else c\n',
    'a for in a subscript': 'a[b for\n',
    'a for in an attribute subscript': 'x.a[b for\n',
    'a for in a number subscript': '1[b for\n',
    'an async in a subscript': 'a[b async\n',
    'a for after two subscript items': 'a[b, c for\n',
    'a for after a starred subscript item': 'a[*b for\n',
    'a for in an outer subscript': 'a[b][c for\n',
    'a for after two attribute subscript items': 'x.a[b, c for\n',
    'a for after a starred number subscript item': '1[*b for\n',
    'an async after two subscript items': 'a[b, b async\n',
    'a for after a starred argument': 'f(*b for\n',
    'a for after a double-starred argument': 'f(**a for\n',
    'a for after a keyword argument': 'f(x=b for\n',
    'a for after a later keyword argument': 'f(c, x=b for\n',
    'a for after a class keyword': 'class C(x=b for\n',
    'a pass and an if': 'a[pass if\n',
    'a pass, then a name on the next line': 'a[: pass\nb = 1\n',
    'a call beside a starred item, then two names on the next line': '[*a f(\n  x y\n',
    # A def's return annotation: its parse, not the colon after it, decides.
    'a break after a slice colon': 'def f() -> a[: break\n',
    'a pass after a slice colon, then a name on the next line': 'def f() -> a[: pass\nx = 1\n',
    'a pass in a return annotation tuple': 'def f() -> (a, pass\n',
    'a pass as a return annotation comprehension target': 'def f() -> [a for pass\n',
    'a pass as a return annotation dict value': 'def f() -> {a: pass\n',
    'a return annotation operator with no operand, then a bracket': 'def f() -> a + : [\n',
    'a pass in a closed slice, then a bracket': 'def f() -> a[: pass]: (\n',
    'a pass after a return annotation subscript, then a bracket': 'def f() -> a[1] pass (\n',
    'a lambda return annotation, then a bracket': 'def f() -> lambda: pass [\n',
    'a return annotation operator with no operand, a bracket on the next line': 'def f() -> a + :\n(\n',
    # An error CPython raises only after the parse.
    'a duplicate argument': 'def f(a, a): pass\nx = (\n',
    'a duplicate type parameter': 'def f[T, T](): pass\nx = (\n',
    'import * in a function': 'def f():\n  from m import *\nx = (\n',
}

RESULTS = {name: error_of(src) for name, src in CASES.items()}


EXPECTED = {
    'a second equals sign': ('invalid syntax', 1, 5, 1, 6),
    'a second equals sign before a list': ('invalid syntax', 1, 5, 1, 6),
    'an operator with no operand': ('invalid syntax', 1, 4, 1, 5),
    'a missing comma, then a call': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'a dangling dot in an import': ('invalid syntax', 1, 13, 1, 14),
    'a colon opening a parameter list': ('invalid syntax', 1, 7, 1, 8),
    'a colon opening a class base list': ('invalid syntax', 1, 9, 1, 10),
    'a second equals sign inside the bracket': ('invalid syntax', 1, 4, 1, 5),
    'a bracket after try': ("expected ':'", 1, 5, 1, 6),
    'a bracket after break': ('invalid syntax', 1, 7, 1, 8),
    'a name after a comprehension': ('invalid syntax', 1, 16, 1, 17),
    'a missing comma inside the bracket': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9),
    'an error on the line before': ('invalid syntax', 1, 5, 1, 6),
    'a missing colon on the line before': ("expected ':'", 1, 5, 1, 6),
    "the '==' hint on the line before": ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 4, 1, 9),
    'a bare not on the line before': ('invalid syntax', 1, 10, 1, 11),
    'a brace after a class name': ('invalid syntax', 1, 9, 1, 10),
    'a brace after a class base list': ('invalid syntax', 1, 12, 1, 13),
    'a brace after an empty base list': ('invalid syntax', 1, 11, 1, 12),
    'a brace after an import': ('invalid syntax', 1, 10, 1, 11),
    'a brace after a from import': ('invalid syntax', 1, 17, 1, 18),
    'a brace after a lambda parameter': ('invalid syntax', 1, 10, 1, 11),
    'a brace after a starred parameter': ('invalid syntax', 1, 10, 1, 11),
    'a closed brace after a double-starred item': ('invalid syntax', 1, 6, 1, 7),
    'a closed brace after a comprehension iterable': ('invalid syntax', 1, 16, 1, 17),
    "a closed brace after the '==' hint": ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 4, 1, 9),
    "a brace and a colon after the '==' hint": ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 4, 1, 9),
    "a brace and a for after the '==' hint": ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 4, 1, 9),
    'a brace and a for after a later starred item': ('invalid syntax', 1, 8, 1, 9),
    "a call after the '==' hint": ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 4, 1, 9),
    'an equals sign in an assert': ('invalid syntax', 1, 10, 1, 11),
    'an equals sign in a for iterable': ('invalid syntax', 1, 12, 1, 13),
    'an equals sign in a with item': ('invalid syntax', 1, 8, 1, 9),
    'an equals sign in a comprehension condition': ('invalid syntax', 1, 24, 1, 25),
    'a call beside a later starred item': ('invalid syntax', 1, 8, 1, 9),
    'a call beside a starred assignment value': ('invalid syntax', 1, 8, 1, 9),
    'a call beside a double-starred dict item': ('invalid syntax', 1, 6, 1, 7),
    'a call beside a starred parameter': ('invalid syntax', 1, 10, 1, 11),
    'a call beside a comprehension iterable': ('invalid syntax', 1, 16, 1, 17),
    'a pass after an operator': ('invalid syntax', 1, 6, 1, 10),
    'a pass after an attribute': ('invalid syntax', 1, 6, 1, 10),
    'a pass beside a number': ('invalid syntax', 1, 7, 1, 8),
    'a pass in a parameter list': ('invalid syntax', 1, 10, 1, 14),
    'a pass in a lambda parameter list': ('invalid syntax', 1, 13, 1, 17),
    'a pass in an import list': ('invalid syntax', 1, 19, 1, 23),
    'a pass in a comprehension condition': ('invalid syntax', 1, 18, 1, 22),
    'a pass after a later starred item': ('invalid syntax', 1, 10, 1, 14),
    'a pass after a double-starred dict item': ('invalid syntax', 1, 10, 1, 14),
    'a pass, then a name': ('invalid syntax', 1, 3, 1, 7),
    'a for after a slice': ('invalid syntax', 1, 7, 1, 10),
    'a name after a for in a subscript': ('invalid syntax', 1, 5, 1, 8),
    'a for after two tuple items': ('invalid syntax', 1, 7, 1, 10),
    'a for after two with items': ('invalid syntax', 1, 12, 1, 15),
    'a for after a dict item and a key': ('invalid syntax', 1, 13, 1, 16),
    'nothing earlier': ("'(' was never closed", 1, 5, 1, 0),
    'an error on a later line than the bracket': ("'(' was never closed", 1, 1, 1, 0),
    'the expression beside a number': ("'(' was never closed", 1, 9, 1, 0),
    'three names side by side': ("'{' was never closed", 1, 7, 1, 0),
    'a bracket after a bare not': ("'(' was never closed", 1, 11, 1, 0),
    'a call after an equals sign in a condition': ("'(' was never closed", 1, 10, 1, 0),
    'a brace after a walrus': ("'{' was never closed", 1, 8, 1, 0),
    'a brace after as': ("'{' was never closed", 1, 13, 1, 0),
    'a brace after a match subject': ("'{' was never closed", 1, 9, 1, 0),
    'a brace after a starred item': ("'{' was never closed", 1, 5, 1, 0),
    'a brace after a double-starred item': ("'{' was never closed", 1, 6, 1, 0),
    'a brace after a comprehension iterable': ("'{' was never closed", 1, 16, 1, 0),
    'a brace after a comprehension condition': ("'{' was never closed", 1, 21, 1, 0),
    "a brace after the '==' hint": ("'{' was never closed", 1, 10, 1, 0),
    'a brace, then two items': ("'{' was never closed", 1, 5, 1, 0),
    'a brace, then a starred item': ("'{' was never closed", 1, 5, 1, 0),
    'a call beside a starred first item': ("'(' was never closed", 1, 6, 1, 0),
    'a call beside a starred argument': ("'(' was never closed", 1, 10, 1, 0),
    'a call beside a double-starred argument': ("'(' was never closed", 1, 8, 1, 0),
    'a call beside a starred subscript': ("'(' was never closed", 1, 10, 1, 0),
    'a call beside a starred group item': ("'(' was never closed", 1, 6, 1, 0),
    'an or after a starred item': ("'(' was never closed", 1, 11, 1, 0),
    'a product as a starred item': ("'(' was never closed", 1, 10, 1, 0),
    'a conditional with no else after a starred item': ("'{' was never closed", 1, 14, 1, 0),
    'a nested conditional with no else': ("'{' was never closed", 1, 22, 1, 0),
    'a pass in a subscript': ("'[' was never closed", 1, 2, 1, 0),
    'a pass after a slice colon': ("'[' was never closed", 1, 13, 1, 0),
    'a pass after a name in a call': ("'(' was never closed", 1, 2, 1, 0),
    'a pass after a comma': ("'(' was never closed", 1, 2, 1, 0),
    'a pass as a dict value': ("'{' was never closed", 1, 1, 1, 0),
    'a pass as a lambda body': ("'(' was never closed", 1, 2, 1, 0),
    'a pass as a keyword argument': ("'(' was never closed", 1, 2, 1, 0),
    'a pass as a default': ("'(' was never closed", 1, 6, 1, 0),
    'a pass as a comprehension target': ("'[' was never closed", 1, 1, 1, 0),
    'a pass as a starred argument': ("'(' was never closed", 1, 2, 1, 0),
    'a pass in a call after an equals sign in a condition': ("'(' was never closed", 1, 10, 1, 0),
    'a break and an if': ("'[' was never closed", 1, 2, 1, 0),
    'a continue and a whole conditional': ("'[' was never closed", 1, 2, 1, 0),
    'a for in a subscript': ("'[' was never closed", 1, 2, 1, 0),
    'a for in an attribute subscript': ("'[' was never closed", 1, 4, 1, 0),
    'a for in a number subscript': ("'[' was never closed", 1, 2, 1, 0),
    'an async in a subscript': ("'[' was never closed", 1, 2, 1, 0),
    'a for after two subscript items': ("'[' was never closed", 1, 2, 1, 0),
    'a for after a starred subscript item': ("'[' was never closed", 1, 2, 1, 0),
    'a for in an outer subscript': ("'[' was never closed", 1, 5, 1, 0),
    'a for after two attribute subscript items': ("'[' was never closed", 1, 4, 1, 0),
    'a for after a starred number subscript item': ("'[' was never closed", 1, 2, 1, 0),
    'an async after two subscript items': ("'[' was never closed", 1, 2, 1, 0),
    'a for after a starred argument': ("'(' was never closed", 1, 2, 1, 0),
    'a for after a double-starred argument': ("'(' was never closed", 1, 2, 1, 0),
    'a for after a keyword argument': ("'(' was never closed", 1, 2, 1, 0),
    'a for after a later keyword argument': ("'(' was never closed", 1, 2, 1, 0),
    'a for after a class keyword': ("'(' was never closed", 1, 8, 1, 0),
    'a pass and an if': ("'[' was never closed", 1, 2, 1, 0),
    'a pass, then a name on the next line': ("'[' was never closed", 1, 2, 1, 0),
    'a call beside a starred item, then two names on the next line': ("'(' was never closed", 1, 6, 1, 0),
    'a break after a slice colon': ("'[' was never closed", 1, 13, 1, 0),
    'a pass after a slice colon, then a name on the next line': ("'[' was never closed", 1, 13, 1, 0),
    'a pass in a return annotation tuple': ("'(' was never closed", 1, 12, 1, 0),
    'a pass as a return annotation comprehension target': ("'[' was never closed", 1, 12, 1, 0),
    'a pass as a return annotation dict value': ("'{' was never closed", 1, 12, 1, 0),
    'a return annotation operator with no operand, then a bracket': ("expected ':'", 1, 14, 1, 15),
    'a pass in a closed slice, then a bracket': ("expected ':'", 1, 13, 1, 14),
    'a pass after a return annotation subscript, then a bracket': ("expected ':'", 1, 17, 1, 21),
    'a lambda return annotation, then a bracket': ("expected ':'", 1, 9, 1, 11),
    'a return annotation operator with no operand, a bracket on the next line': ("expected ':'", 1, 14, 1, 15),
    'a duplicate argument': ("'(' was never closed", 2, 5, 2, 0),
    'a duplicate type parameter': ("'(' was never closed", 2, 5, 2, 0),
    'import * in a function': ("'(' was never closed", 3, 5, 3, 0),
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
