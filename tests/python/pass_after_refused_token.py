"""Where a pass after a token the parse refused is read as a statement.

Inside a bracket, after a colon, CPython's error pass parses an expression, and
where it finds ``pass``, ``break`` or ``continue`` there, ``invalid_expression``
reads on for an ``if`` (its statement-before-if alternative).  That reading
starts only where an expression is parsed.  In ``(b: pass`` the parse refuses
the colon itself, so nothing is parsed after it, and the error raised before
the bracket stands: ``f(x for x in y, (b: pass`` is ``Generator expression must
be parenthesized``.

Grail's parse refused such a token one position late: ``expect:value:``
consumed the token before testing it, so the reading of what came after the
refusal started at the ``pass``, which then read to the end of the input and
made the bracket the error (#3525).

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
    # A token the parse refused, then a statement: the error before it stands.
    'a colon in a group': 'f(x for x in y, (b: pass',
    'a colon in a list': 'f(x for x in y, [b: pass',
    'a colon after a tuple': 'f(x for x in y, (b, c: pass',
    'break': 'f(x for x in y, (b: break',
    'continue': 'f(x for x in y, (b: continue',
    'a parenthesized name': 'f(x for x in y, ((b): pass',
    'a number': 'f(x for x in y, (1: pass',
    'a conditional after the pass': 'f(x for x in y, (b: pass if c else d',
    'a generator expression': 'f(x for x in y, (b for b in c: pass',
    'a second colon in a dict': 'f(x for x in y, {b: c: pass',
    'the pass on the next line': 'f(x for x in y, (b:\n    pass',
    'a keyword argument': 'f(x for x in y, k=(b: pass',
    'a statement before if, then a colon': 'a[pass if (b: pass',
    'a statement before if, then an equals sign': 'a[pass if (b = pass',
    'a statement before if, then a list': 'a[pass if [b, c = pass',
    # These already agreed.
    'a name after the colon': 'f(x for x in y, (b: c',
    'a pass where the group opens': 'f(x for x in y, (pass',
    'a pass as a keyword argument': 'f(x for x in y, k=pass',
    'a pass in a with target': 'with a as (b: pass',
    'a pass after a colon at the top level': '(b: pass',
    'a closed group': 'f(x for x in y, (b: pass)',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    'a colon in a group': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 1, 15),
    'a colon in a list': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 1, 15),
    'a colon after a tuple': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 1, 15),
    'break': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 1, 15),
    'continue': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 1, 15),
    'a parenthesized name': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 1, 15),
    'a number': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 1, 15),
    'a conditional after the pass': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 1, 15),
    'a generator expression': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 1, 15),
    'a second colon in a dict': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 1, 15),
    'the pass on the next line': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 1, 15),
    'a keyword argument': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 1, 15),
    'a statement before if, then a colon': ('SyntaxError', 'invalid syntax', 1, 3, 1, 7),
    'a statement before if, then an equals sign': ('SyntaxError', 'invalid syntax', 1, 3, 1, 7),
    'a statement before if, then a list': ('SyntaxError', 'invalid syntax', 1, 3, 1, 7),
    'a name after the colon': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 1, 15),
    'a pass where the group opens': ('SyntaxError', "'(' was never closed", 1, 17, 1, 0),
    'a pass as a keyword argument': ('SyntaxError', "'(' was never closed", 1, 2, 1, 0),
    'a pass in a with target': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'a pass after a colon at the top level': ('SyntaxError', 'invalid syntax', 1, 3, 1, 4),
    'a closed group': ('SyntaxError', 'Generator expression must be parenthesized', 1, 3, 1, 15),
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
