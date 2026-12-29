"""Where ``positional argument follows keyword argument`` is reported.

CPython raises it from invalid_arguments' last alternative, ``a=args ','
args`` (Grammar/python.gram:1209), with RAISE_SYNTAX_ERROR: at the last token
the parser has read.  The second ``args`` takes the longest prefix of the
positional argument that parses (``b`` of ``b +``) and reads on over the rest
of the argument list, so the error lands past the argument: ``f(k=a, b, c)``
is at the ``)``.  It is ``... keyword argument unpacking`` when a ``**`` came
before the argument.

Grail raised it at the token right after the argument, and only when the
argument parsed whole, so ``f(k=a, b +)`` was plain invalid syntax (#3461).
That also put it ahead of the errors the rest of the list raises first in
CPython: a missing comma, the legacy print, a keyword's own errors.

Where no prefix of the argument parses, or the one that does is followed by
``:=`` or ``=``, which the second ``args`` refuses, the rule does not apply
and the error is CPython's first pass's plain ``invalid syntax``, at the last
token it read: the argument's first token, or the one after it when that is a
NAME (``f(k=a, b.c := 1)`` is at the ``.``).

Not here, each its own issue: ``f(**k, *b, c)`` ends one token early (#3497);
``f(k=a, b c +)`` is the missing comma, whose second operand Grail does not
take as a prefix (#3217); ``f(k=a, b, *c +)`` is Invalid star expression where
the star's operand has a prefix that parses (#3454's second comment).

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
    # Calls that compile.
    'a star after a keyword': 'f(k=a, *b)',
    'every kind of argument': 'f(a, *b, k=c, **d)',
    'a walrus before a keyword': 'f(y := 1, k=a)',
    # The positional argument's expression fails: its longest prefix is the
    # argument, and the error is where the parse stopped.
    'an operator with no operand': 'f(k=a, b +)',
    'after an attribute': 'f(k=a, b.c +)',
    'after two attributes': 'f(k=a, b.c.d +)',
    'after a walrus': 'f(k=a, b := 1 +)',
    'after a walrus, unpacking': 'f(**a, b := 1 +)',
    'in class bases': 'class C(k=a, b := 1 +): pass',
    'an attribute with no name': 'f(k=a, b.)',
    'inside a call of the argument': 'f(k=a, b(c +))',
    'inside a subscript of the argument': 'f(k=a, b[1 +])',
    'an operator before a star': 'f(k=a, b + * c)',
    'after a list': 'f(k=a, [b, c] +)',
    'after a parenthesized name': 'f(k=a, (b) +)',
    'after a conditional': 'f(k=a, b if c else d +)',
    'after a lambda': 'f(k=a, lambda: 1 +)',
    'on a later line': 'f(k=a,\n b +\n)',
    # A walrus is CPython's assignment_expression, which another ``:='' may
    # follow: the walrus is the argument.
    'a second walrus': 'f(k=a, b := y := 2)',
    'a second walrus, unpacking': 'f(**k, b := y := 2)',
    'a walrus on an attribute after a walrus': 'f(k=a, b := y.c := 2)',
    'a second walrus in a later argument': 'f(k=a, b := y, c := z := 1)',
    # The argument parses: the error is past it, where the list ends.
    'a name': 'f(k=a, b)',
    'a trailing comma': 'f(k=a, b,)',
    'another positional argument': 'f(k=a, b, c)',
    'an operation, then a name': 'f(k=a, b + 1, c)',
    'an operation, then a name, unpacking': 'f(**k, b + 1, c)',
    'after a keyword and a star': 'f(k=a, *b, c)',
    'after a positional and a keyword': 'f(a, k=b, c)',
    'after every kind': 'f(a, *b, k=c, d +)',
    'a comma and a space before the parenthesis': 'f(k=a, b, c, )',
    'a doubled comma': 'f(k=a, b,, c)',
    'a comma on a later line': 'f(k=a, b\n, c +\n)',
    # What comes after it is read as CPython's second args reads it: the
    # ordering checks it would have tripped do not apply.
    'then a keyword': 'f(k=a, b, k2=c)',
    'then a star': 'f(k=a, b, *c)',
    'then a double star': 'f(k=a, b, **c)',
    'a star after a double star and the argument': 'f(**k, b, *c)',
    'then a keyword and a name': 'f(k=a, b, k2=c, d)',
    'then a double star and a name': 'f(k=a, b, **c, d)',
    'then a failed operation': 'f(k=a, b, c +)',
    'then a failed double star': 'f(k=a, b, **c +)',
    'then two names and a failed operation': 'f(k=a, b, c, d +)',
    'then a parenthesis never closed': 'f(k=a, b, (c +)',
    'then a walrus with no value': 'f(k=a, b, c :=)',
    'then a failed walrus value': 'f(k=a, b, c := 1 +)',
    'then a keyword with no value': 'f(k=a, b, c=)',
    'then the same keyword with no value': 'f(k=a, b, k=)',
    'then a failed keyword value': 'f(k=a, b, k=c +)',
    'then a generator expression': 'f(k=a, b, c for c in d)',
    'then a generator expression and a name': 'f(k=a, b, c for c in d, e)',
    'then a lambda with nothing after it': 'f(k=a, b lambda)',
    # No prefix of the argument parses, or a ``:='' or ``='' follows the one
    # that does: the first pass's plain invalid syntax.
    'a walrus with no value': 'f(k=a, b :=)',
    'a walrus with no value, unpacking': 'f(**k, b :=)',
    'a walrus with a space before the parenthesis': 'f(k=a, b := )',
    'a parenthesis never closed, unpacking': 'f(**k, (b +)',
    'a walrus on an attribute': 'f(k=a, b.c := 1)',
    'a walrus on a parenthesized name': 'f(k=a, (b) := 1)',
    'a walrus on a parenthesized walrus': 'f(k=a, (b := y) := 2)',
    'a plus alone': 'f(k=a, + )',
    'a minus alone': 'f(k=a, -)',
    'a not alone': 'f(k=a, not)',
    'a yield': 'f(k=a, yield)',
    # Without a keyword before them these are not the rule's at all.
    'a walrus with no value, no keyword': 'f(a, b :=)',
    'a parenthesis never closed, no keyword': 'f(a, (b +)',
    # Errors of their own, raised before the second args has read on.
    'a missing comma': 'f(k=a, b c)',
    'a missing comma after an operation': 'f(k=a, b + 1, c d)',
    'a missing comma after a walrus': 'f(k=a, x := 1 2)',
    'a missing comma later on': 'f(k=a, b, c, d e)',
    'a missing comma after the argument': 'f(k=a, b, c d)',
    'two missing commas': 'f(k=a, b c d)',
    'a missing comma between numbers': 'f(k=a, 1 2)',
    'a missing comma after strings': "f(k=a, 'x' 'y' z)",
    'the legacy print': 'f(k=a, print b)',
    'the legacy print later on': 'f(k=a, b, print c)',
    'a conditional with no else': 'f(k=a, b if c)',
    'an else with nothing after it': 'f(k=a, b if c else)',
    'a star alone': 'f(k=a, *)',
    'a star alone later on': 'f(k=a, b, *)',
    'a star before an operator': 'f(k=a, b, * +)',
    'a keyword with no value': 'f(k=a, b=)',
    'a keyword on an attribute': 'f(k=a, b.c=1)',
    'a keyword named True': 'f(k=a, True=1)',
    'a keyword named True later on': 'f(k=a, b, True=1)',
    'a keyword on an attribute later on': 'f(k=a, b, c.d=1)',
    'a keyword on a parenthesized name later on': 'f(k=a, b, (c) = 1)',
    'a keyword value running into a comprehension': 'f(k=a, b, c=d for d in e)',
    'an unparenthesized generator expression': 'f(k=a, b for b in c)',
    'an unparenthesized generator expression, then a name': 'f(k=a, b for b in c, d)',
    'an unparenthesized generator expression, unpacking': 'f(**k, b for b in c)',
    'a star after a double star': 'f(**k, *b)',
    'a bracket closed by a parenthesis': 'f(k=a, [b +)',
    'a parenthesis never closed': 'f(k=a, b +',
    'a parenthesis never closed after the argument': 'f(k=a, b',
    'a parenthesis never closed after two arguments': 'f(k=a, b, c +',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    'a star after a keyword': 'compiled',
    'every kind of argument': 'compiled',
    'a walrus before a keyword': 'compiled',
    'an operator with no operand': ('SyntaxError', 'positional argument follows keyword argument', 1, 11, 1, 12),
    'after an attribute': ('SyntaxError', 'positional argument follows keyword argument', 1, 13, 1, 14),
    'after two attributes': ('SyntaxError', 'positional argument follows keyword argument', 1, 15, 1, 16),
    'after a walrus': ('SyntaxError', 'positional argument follows keyword argument', 1, 16, 1, 17),
    'after a walrus, unpacking': ('SyntaxError', 'positional argument follows keyword argument unpacking', 1, 16, 1, 17),
    'in class bases': ('SyntaxError', 'positional argument follows keyword argument', 1, 22, 1, 23),
    'an attribute with no name': ('SyntaxError', 'positional argument follows keyword argument', 1, 10, 1, 11),
    'inside a call of the argument': ('SyntaxError', 'positional argument follows keyword argument', 1, 13, 1, 14),
    'inside a subscript of the argument': ('SyntaxError', 'positional argument follows keyword argument', 1, 13, 1, 14),
    'an operator before a star': ('SyntaxError', 'positional argument follows keyword argument', 1, 12, 1, 13),
    'after a list': ('SyntaxError', 'positional argument follows keyword argument', 1, 16, 1, 17),
    'after a parenthesized name': ('SyntaxError', 'positional argument follows keyword argument', 1, 13, 1, 14),
    'after a conditional': ('SyntaxError', 'positional argument follows keyword argument', 1, 23, 1, 24),
    'after a lambda': ('SyntaxError', 'positional argument follows keyword argument', 1, 19, 1, 20),
    'on a later line': ('SyntaxError', 'positional argument follows keyword argument', 3, 1, 3, 2),
    'a second walrus': ('SyntaxError', 'positional argument follows keyword argument', 1, 15, 1, 17),
    'a second walrus, unpacking': ('SyntaxError', 'positional argument follows keyword argument unpacking', 1, 15, 1, 17),
    'a walrus on an attribute after a walrus': ('SyntaxError', 'positional argument follows keyword argument', 1, 17, 1, 19),
    'a second walrus in a later argument': ('SyntaxError', 'positional argument follows keyword argument', 1, 23, 1, 25),
    'a name': ('SyntaxError', 'positional argument follows keyword argument', 1, 9, 1, 10),
    'a trailing comma': ('SyntaxError', 'positional argument follows keyword argument', 1, 10, 1, 11),
    'another positional argument': ('SyntaxError', 'positional argument follows keyword argument', 1, 12, 1, 13),
    'an operation, then a name': ('SyntaxError', 'positional argument follows keyword argument', 1, 16, 1, 17),
    'an operation, then a name, unpacking': ('SyntaxError', 'positional argument follows keyword argument unpacking', 1, 16, 1, 17),
    'after a keyword and a star': ('SyntaxError', 'positional argument follows keyword argument', 1, 13, 1, 14),
    'after a positional and a keyword': ('SyntaxError', 'positional argument follows keyword argument', 1, 12, 1, 13),
    'after every kind': ('SyntaxError', 'positional argument follows keyword argument', 1, 18, 1, 19),
    'a comma and a space before the parenthesis': ('SyntaxError', 'positional argument follows keyword argument', 1, 14, 1, 15),
    'a doubled comma': ('SyntaxError', 'positional argument follows keyword argument', 1, 10, 1, 11),
    'a comma on a later line': ('SyntaxError', 'positional argument follows keyword argument', 3, 1, 3, 2),
    'then a keyword': ('SyntaxError', 'positional argument follows keyword argument', 1, 15, 1, 16),
    'then a star': ('SyntaxError', 'positional argument follows keyword argument', 1, 13, 1, 14),
    'then a double star': ('SyntaxError', 'positional argument follows keyword argument', 1, 14, 1, 15),
    'a star after a double star and the argument': ('SyntaxError', 'positional argument follows keyword argument unpacking', 1, 13, 1, 14),
    'then a keyword and a name': ('SyntaxError', 'positional argument follows keyword argument', 1, 18, 1, 19),
    'then a double star and a name': ('SyntaxError', 'positional argument follows keyword argument', 1, 17, 1, 18),
    'then a failed operation': ('SyntaxError', 'positional argument follows keyword argument', 1, 14, 1, 15),
    'then a failed double star': ('SyntaxError', 'positional argument follows keyword argument', 1, 16, 1, 17),
    'then two names and a failed operation': ('SyntaxError', 'positional argument follows keyword argument', 1, 17, 1, 18),
    'then a parenthesis never closed': ('SyntaxError', 'positional argument follows keyword argument', 1, 15, 1, 16),
    'then a walrus with no value': ('SyntaxError', 'positional argument follows keyword argument', 1, 15, 1, 16),
    'then a failed walrus value': ('SyntaxError', 'positional argument follows keyword argument', 1, 19, 1, 20),
    'then a keyword with no value': ('SyntaxError', 'positional argument follows keyword argument', 1, 13, 1, 14),
    'then the same keyword with no value': ('SyntaxError', 'positional argument follows keyword argument', 1, 13, 1, 14),
    'then a failed keyword value': ('SyntaxError', 'positional argument follows keyword argument', 1, 16, 1, 17),
    'then a generator expression': ('SyntaxError', 'positional argument follows keyword argument', 1, 13, 1, 16),
    'then a generator expression and a name': ('SyntaxError', 'positional argument follows keyword argument', 1, 13, 1, 16),
    'then a lambda with nothing after it': ('SyntaxError', 'positional argument follows keyword argument', 1, 16, 1, 17),
    'a walrus with no value': ('SyntaxError', 'invalid syntax', 1, 10, 1, 12),
    'a walrus with no value, unpacking': ('SyntaxError', 'invalid syntax', 1, 10, 1, 12),
    'a walrus with a space before the parenthesis': ('SyntaxError', 'invalid syntax', 1, 10, 1, 12),
    'a parenthesis never closed, unpacking': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'a walrus on an attribute': ('SyntaxError', 'invalid syntax', 1, 9, 1, 10),
    'a walrus on a parenthesized name': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'a walrus on a parenthesized walrus': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'a plus alone': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'a minus alone': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'a not alone': ('SyntaxError', 'invalid syntax', 1, 8, 1, 11),
    'a yield': ('SyntaxError', 'invalid syntax', 1, 8, 1, 13),
    'a walrus with no value, no keyword': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'a parenthesis never closed, no keyword': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'a missing comma': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11),
    'a missing comma after an operation': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 15, 1, 18),
    'a missing comma after a walrus': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 13, 1, 16),
    'a missing comma later on': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 14, 1, 17),
    'a missing comma after the argument': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14),
    'two missing commas': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11),
    'a missing comma between numbers': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11),
    'a missing comma after strings': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 17),
    'the legacy print': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 8, 1, 15),
    'the legacy print later on': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 11, 1, 18),
    'a conditional with no else': ('SyntaxError', "expected 'else' after 'if' expression", 1, 8, 1, 14),
    'an else with nothing after it': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 19, 1, 20),
    'a star alone': ('SyntaxError', 'Invalid star expression', 1, 9, 1, 10),
    'a star alone later on': ('SyntaxError', 'Invalid star expression', 1, 12, 1, 13),
    'a star before an operator': ('SyntaxError', 'Invalid star expression', 1, 14, 1, 15),
    'a keyword with no value': ('SyntaxError', 'expected argument value expression', 1, 8, 1, 10),
    'a keyword on an attribute': ('SyntaxError', 'expression cannot contain assignment, perhaps you meant "=="?', 1, 8, 1, 12),
    'a keyword named True': ('SyntaxError', 'cannot assign to True', 1, 8, 1, 13),
    'a keyword named True later on': ('SyntaxError', 'cannot assign to True', 1, 11, 1, 16),
    'a keyword on an attribute later on': ('SyntaxError', 'expression cannot contain assignment, perhaps you meant "=="?', 1, 11, 1, 15),
    'a keyword on a parenthesized name later on': ('SyntaxError', 'expression cannot contain assignment, perhaps you meant "=="?', 1, 12, 1, 16),
    'a keyword value running into a comprehension': ('SyntaxError', "invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 11, 1, 13),
    'an unparenthesized generator expression': ('SyntaxError', 'Generator expression must be parenthesized', 1, 8, 1, 20),
    'an unparenthesized generator expression, then a name': ('SyntaxError', 'Generator expression must be parenthesized', 1, 8, 1, 20),
    'an unparenthesized generator expression, unpacking': ('SyntaxError', 'Generator expression must be parenthesized', 1, 8, 1, 20),
    'a star after a double star': ('SyntaxError', 'iterable argument unpacking follows keyword argument unpacking', 1, 6, 1, 10),
    'a bracket closed by a parenthesis': ('SyntaxError', "closing parenthesis ')' does not match opening parenthesis '['", 1, 12, 1, 12),
    'a parenthesis never closed': ('SyntaxError', "'(' was never closed", 1, 2, 1, 0),
    'a parenthesis never closed after the argument': ('SyntaxError', "'(' was never closed", 1, 2, 1, 0),
    'a parenthesis never closed after two arguments': ('SyntaxError', "'(' was never closed", 1, 2, 1, 0),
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
