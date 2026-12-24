"""A string literal followed by another expression inside brackets is a
missing comma.

``f("x" y)`` is ``invalid syntax. Perhaps you forgot a comma?'' from the
string to ``y``, as ``f(1 y)`` is.  Grail answered plain ``invalid syntax''
at ``y``.  Before the missing-comma rule it tries the one for a string whose
inner quotes ended it early (``"a" b "c"``, ``Is this intended to be part of
the string?''), and when that rule did not apply it left the parse at the
expressions it had tried, where the missing-comma rule could not find the
string.  test_traceback's test_caret_multiline_expression_syntax_error
renders one of these (#3069).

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


def rendered(src):
    try:
        compile(src, '?', 'exec')
        return 'compiled'
    except SyntaxError as e:
        return traceback.format_exception_only(e)[1:-1]


CASES = {
    'a string then a name, in a call': 'f("x" y)\n',
    'a string then a keyword argument': 'f("x" y=1)\n',
    'a string then a name on the next line': 'f("x"\n  y)\n',
    'a string then a name, in a list': '["x" y]\n',
    'a string then a name, then a comma': 'f("x" y, "z")\n',
    'a string then a call': 'f("x" g())\n',
    'a bytes literal then a name': 'f(b"x" y)\n',
    'a number then a name': 'f(1 y)\n',
    'a string after an operator then a name': 'f(1 + "x" y)\n',
    'a string then a name outside brackets': 'x = "a" b\n',
    'a string interrupted by a name': 'f("a" b "c")\n',
    'a string interrupted by two names': 'x = ("a" b c "d")\n',
}

RESULTS = {name: error_of(src) for name, src in CASES.items()}

# test_traceback's second case: the missing comma before a keyword argument
# on the next line, rendered.
DUMMY_CALL = 'dummy_call(\n    "dummy value"\n    foo="bar",\n)\n'
RESULTS['a keyword argument on the line after a string'] = error_of(DUMMY_CALL)
RESULTS['a keyword argument on the line after a string, rendered'] = rendered(DUMMY_CALL)


EXPECTED = {
    'a string then a name, in a call': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 8),
    'a string then a keyword argument': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 8),
    'a string then a name on the next line': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 4),
    'a string then a name, in a list': ('invalid syntax. Perhaps you forgot a comma?', 1, 2, 1, 7),
    'a string then a name, then a comma': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 8),
    'a string then a call': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 10),
    'a bytes literal then a name': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 9),
    'a number then a name': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6),
    'a string after an operator then a name': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 12),
    'a string then a name outside brackets': ('invalid syntax', 1, 9, 1, 10),
    'a string interrupted by a name': ('invalid syntax. Is this intended to be part of the string?', 1, 7, 1, 8),
    'a string interrupted by two names': ('invalid syntax. Is this intended to be part of the string?', 1, 10, 1, 13),
    'a keyword argument on the line after a string': ('invalid syntax. Perhaps you forgot a comma?', 2, 5, 3, 8),
    'a keyword argument on the line after a string, rendered': ['    "dummy value"\n', '    ^^^^^^^^^^^^^\n'],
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
