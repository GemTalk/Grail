"""Where a statement that opens with ``type`` and a name, but is no alias, fails.

At the head of a simple statement CPython's first pass tries ``type_alias:
"type" NAME [type_params] '=' expression``.  After the name it reads one more
token, looking for the ``[`` or the ``=``.  When neither is there, the
expression statement ``type`` refuses the name, and ``_PyPegen_run_parser``
places the generic error on the furthest token the first pass read: the one
after the name.  So ``type a, b`` is invalid syntax at the comma.

Grail looked at that token without noting it as read, so its error stood on
the name (#3535).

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
    # The token after the name, which the alias rule read.
    'a comma after the name': 'type a, b',
    'a second name': 'type a b',
    'the end of the line': 'type a',
    'an operator': 'type a + b',
    'a call': 'type a(b)',
    'an attribute': 'type a.b = 1',
    'an annotation': 'type a: int',
    'a semicolon': 'type a; b',
    'the next line': 'type a\nb',
    'a string': "type a 'b'",
    'a walrus': 'type a := 1',
    'an augmented assignment': 'type a += 1',
    'an arrow': 'type a -> b',
    'a lambda': 'type a lambda: b',
    'a closed group after a comma': 'type a, (b)',
    'a continuation line': 'type a\\\n b',
    'a bracket on a later line': 'type a b\nx = (',
    'a soft keyword as the name': 'type match b',
    'type as the name': 'type type b',
    # Wherever a simple statement starts.
    'after a semicolon': 'x = 1; type a, b',
    'a second type statement': 'type a; type b c',
    'in a one-line suite': 'if x: type a b',
    'in a with suite': 'with x: type a b',
    'in a function': 'def f():\n    type a, b',
    # After and inside a generic def, class or alias, which Grail rewrites
    # in the token stream.
    'after a generic function': 'def f[T](): pass\ntype a, b',
    'after a generic class': 'class C[T]: pass\ntype a, b',
    'after a generic alias': 'type A[T] = int\ntype a, b',
    'in a generic function': 'def f[T]():\n    type a, b',
    'in a generic class': 'class C[T]:\n    type a + b',
    # These already agreed.
    'a number after type': 'type 1',
    'type called': 'type(a) b',
    'type assigned': 'type = 1 b',
    'type in an assignment value': 'x = type a b',
    'type in a lambda': 'lambda: type a b',
    'an alias with a name after it': 'type a = 1 b',
    'type parameters then a name': 'type a[b] c',
    'a group left open after the name': 'type a (b',
    'a group left open after a second name': 'type a b (c',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    'a comma after the name': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a second name': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'the end of the line': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'an operator': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'a call': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'an attribute': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'an annotation': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a semicolon': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'the next line': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a string': ('SyntaxError', 'invalid syntax', 1, 8, 1, 11),
    'a walrus': ('SyntaxError', 'invalid syntax', 1, 8, 1, 10),
    'an augmented assignment': ('SyntaxError', 'invalid syntax', 1, 8, 1, 10),
    'an arrow': ('SyntaxError', 'invalid syntax', 1, 8, 1, 10),
    'a lambda': ('SyntaxError', 'invalid syntax', 1, 8, 1, 14),
    'a closed group after a comma': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'a continuation line': ('SyntaxError', 'invalid syntax', 2, 2, 2, 3),
    'a bracket on a later line': ('SyntaxError', 'invalid syntax', 1, 8, 1, 9),
    'a soft keyword as the name': ('SyntaxError', 'invalid syntax', 1, 12, 1, 13),
    'type as the name': ('SyntaxError', 'invalid syntax', 1, 11, 1, 12),
    'after a semicolon': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'a second type statement': ('SyntaxError', 'invalid syntax', 1, 7, 1, 8),
    'in a one-line suite': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'in a with suite': ('SyntaxError', 'invalid syntax', 1, 16, 1, 17),
    'in a function': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'after a generic function': ('SyntaxError', 'invalid syntax', 2, 7, 2, 8),
    'after a generic class': ('SyntaxError', 'invalid syntax', 2, 7, 2, 8),
    'after a generic alias': ('SyntaxError', 'invalid syntax', 2, 7, 2, 8),
    'in a generic function': ('SyntaxError', 'invalid syntax', 2, 11, 2, 12),
    'in a generic class': ('SyntaxError', 'invalid syntax', 2, 12, 2, 13),
    'a number after type': ('SyntaxError', 'invalid syntax', 1, 6, 1, 7),
    'type called': ('SyntaxError', 'invalid syntax', 1, 9, 1, 10),
    'type assigned': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'type in an assignment value': ('SyntaxError', 'invalid syntax', 1, 10, 1, 11),
    'type in a lambda': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'an alias with a name after it': ('SyntaxError', 'invalid syntax', 1, 12, 1, 13),
    'type parameters then a name': ('SyntaxError', 'invalid syntax', 1, 11, 1, 12),
    'a group left open after the name': ('SyntaxError', "'(' was never closed", 1, 8, 1, 0),
    'a group left open after a second name': ('SyntaxError', "'(' was never closed", 1, 10, 1, 0),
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
