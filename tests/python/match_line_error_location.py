"""Where the generic SyntaxError lands on a line that opens with ``match``
and is not a match statement.

CPython's first pass tries match_stmt before the expression statement, and
it reads ``"match" subject_expr ':' NEWLINE``.  So on such a line it read the
token where the subject stops, looking for the colon, and the token after a
colon, looking for the end of the line.  The generic error goes to the
furthest token the first pass read: ``match a: pass`` is invalid syntax at
the ``pass`` and ``match a b`` at the ``b``.  A bare ``not`` that ends the
subject read the token after it, looking for ``in``, and a subject that does
not parse read as far as its own error.  match_stmt is tried only where
``match`` opens its line, so after a semicolon or in a one-line suite the
error stays where the expression statement stopped.

Grail reported where the rest of the line stopped, at the ``a`` (#3439).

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


SOURCES = {
    # The subject parses up to a colon: the error is at the token after it.
    'a name subject': 'match a: pass\n',
    'a tuple subject': 'match a, b: pass\n',
    'an attribute subject': 'match a.b: pass\n',
    'an or subject': 'match a | b: pass\n',
    'a number subject': 'match 1: pass\n',
    'a string subject': 'match "s": pass\n',
    'a set subject': 'match {a}: pass\n',
    'an ellipsis subject': 'match ...: pass\n',
    'a not subject': 'match not a: pass\n',
    'a lambda subject': 'match lambda: 0: pass\n',
    'a walrus subject': 'match a := 1: pass\n',
    'a starred tuple subject': 'match a, *b: pass\n',
    'a conditional subject': 'match a if b else c: pass\n',
    'an assignment after the colon': 'match a: x = 1\n',
    'a print statement after the colon': 'match a: print "x"\n',
    'an unfinished expression after the colon': 'match a: 1 +\n',
    'an open bracket after the colon': 'match a: (\n',
    'two statements after the colon': 'match a: pass; pass\n',
    'a keyword after the colon': 'match a: else\n',
    'in a def body': 'def f():\n    match a: pass\n',
    'in a class body': 'class C:\n    match a: pass\n',
    'after a dedent': 'if 1:\n    pass\nmatch a: pass\n',
    'after a match statement': 'match x:\n    case 1: pass\nmatch a: pass\n',
    'with a line after it': 'match a: pass\nx = 1\n',
    # The subject stops before a colon: the error is where it stops.
    'two names': 'match a b: pass\n',
    'two names, no colon': 'match a b\n',
    'a generator without brackets': 'match x for x in y: pass\n',
    'a semicolon after the subject': 'match a; b: pass\n',
    'two names in a def body': 'def f():\n    match a b: pass\n',
    # A bare not read the token after it; a subject that fails, its error.
    'a bare not': 'match a not x\n',
    'a bare not before the colon': 'match a not: pass\n',
    'a subject that does not parse': 'match 1 +: pass\n',
    # No match statement is tried: the error stays where the line stopped.
    'after a semicolon': 'x = 1; match a: pass\n',
    'in a one-line suite': 'if x: match a: pass\n',
    'two names after a semicolon': 'x = 1; match a b: pass\n',
    # Already CPython's, and kept.
    'a negated subject, read as an annotation': 'match -a: pass\n',
    'a parenthesized subject, read as a call': 'match (a): pass\n',
    'a list subject, read as a subscript': 'match [a]: pass\n',
    'a missing colon': 'match a\n',
    'a tokenizer error after the colon': 'match a: )\n',
    'a comment after the colon': 'match a: # c\n',
    'a parenthesized walrus target': 'match (a) :=\n',
    'match used as a name': 'match = 1\nmatch(x)\nmatch[i] = 2\nmatch.x\n',
    'an annotated subscript': 'match[a]: int = 1\n',
}

RESULTS = {k: error_of(v) for k, v in SOURCES.items()}


EXPECTED = {
    'a name subject': ('SyntaxError', 'invalid syntax', 1, 10, 1, 14),
    'a tuple subject': ('SyntaxError', 'invalid syntax', 1, 13, 1, 17),
    'an attribute subject': ('SyntaxError', 'invalid syntax', 1, 12, 1, 16),
    'an or subject': ('SyntaxError', 'invalid syntax', 1, 14, 1, 18),
    'a number subject': ('SyntaxError', 'invalid syntax', 1, 10, 1, 14),
    'a string subject': ('SyntaxError', 'invalid syntax', 1, 12, 1, 16),
    'a set subject': ('SyntaxError', 'invalid syntax', 1, 12, 1, 16),
    'an ellipsis subject': ('SyntaxError', 'invalid syntax', 1, 12, 1, 16),
    'a not subject': ('SyntaxError', 'invalid syntax', 1, 14, 1, 18),
    'a lambda subject': ('SyntaxError', 'invalid syntax', 1, 18, 1, 22),
    'a walrus subject': ('SyntaxError', 'invalid syntax', 1, 15, 1, 19),
    'a starred tuple subject': ('SyntaxError', 'invalid syntax', 1, 14, 1, 18),
    'a conditional subject': ('SyntaxError', 'invalid syntax', 1, 22, 1, 26),
    'an assignment after the colon': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'a print statement after the colon': ('SyntaxError', 'invalid syntax', 1, 10, 1, 15),
    'an unfinished expression after the colon': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'an open bracket after the colon': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'two statements after the colon': ('SyntaxError', 'invalid syntax', 1, 10, 1, 14),
    'a keyword after the colon': ('SyntaxError', 'invalid syntax', 1, 10, 1, 14),
    'in a def body': ('SyntaxError', 'invalid syntax', 2, 14, 2, 18),
    'in a class body': ('SyntaxError', 'invalid syntax', 2, 14, 2, 18),
    'after a dedent': ('SyntaxError', 'invalid syntax', 3, 10, 3, 14),
    'after a match statement': ('SyntaxError', 'invalid syntax', 3, 10, 3, 14),
    'with a line after it': ('SyntaxError', 'invalid syntax', 1, 10, 1, 14),
    'two names': ('SyntaxError', 'invalid syntax', 1, 9, 1, 10),
    'two names, no colon': ('SyntaxError', 'invalid syntax', 1, 9, 1, 10),
    'a generator without brackets': ('SyntaxError', 'invalid syntax', 1, 9, 1, 12),
    'a semicolon after the subject': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'two names in a def body': ('SyntaxError', 'invalid syntax', 2, 13, 2, 14),
    'a bare not': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'a bare not before the colon': ('SyntaxError', 'invalid syntax', 1, 12, 1, 13),
    'a subject that does not parse': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'after a semicolon': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'in a one-line suite': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'two names after a semicolon': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'a negated subject, read as an annotation': ('SyntaxError', 'invalid syntax', 1, 11, 1, 15),
    'a parenthesized subject, read as a call': ('SyntaxError', 'invalid syntax', 1, 12, 1, 16),
    'a list subject, read as a subscript': ('SyntaxError', 'invalid syntax', 1, 12, 1, 16),
    'a missing colon': ('SyntaxError', "expected ':'", 1, 8, 1, 9),
    'a tokenizer error after the colon': ('SyntaxError', "unmatched ')'", 1, 10, 1, 10),
    'a comment after the colon': ('IndentationError', "expected an indented block after 'match' statement on line 1", 1, 13, 1, -1),
    'a parenthesized walrus target': ('SyntaxError', 'invalid syntax', 1, 11, 1, 13),
    'match used as a name': 'compiled',
    'an annotated subscript': 'compiled',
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
