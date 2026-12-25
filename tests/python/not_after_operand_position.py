"""A bare ``not`` after an operand is invalid syntax at the token after it.

CPython reports its generic "invalid syntax" at the furthest token its first
pass read: ``_PyPegen_run_parser`` (Parser/pegen.c) takes that token before
the second pass, the one with the invalid_ rules.  After an operand, a ``not``
can only begin ``not in``.  So ``notin_bitwise_or`` reads the ``not`` and then
the token after it, looking for the ``in``, and the error lands on that token:
``f(a not)`` is invalid syntax at the ``)``.  Grail reported the ``not``
(#3213).

Where CPython's first pass reads no comparison, the error stays at the
``not``: after a del target, a for target, an ``as`` target, an import, a
parameter, a pattern, and the operand of a star.  Grail reads some of those as
expressions to name a bad target, and must not move the error there.

Left out, each a separate defect on main as well:

- a ``not`` after an arithmetic operator, ``f(a + not)`` (#3218);
- an error on a line that ends in a comment (#3219);
- an error after an ``as`` target inside a parenthesized ``with`` (#3220).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
import traceback


def error_of(src, mode='exec'):
    try:
        compile(src, '?', mode)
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
    # After the ``not``: the token notin_bitwise_or read looking for ``in``.
    'a call argument': 'f(a not)\n',
    'a call argument that is a number': 'f(1 not)\n',
    'a call argument that is a string': 'f("s" not)\n',
    'a call argument that is an attribute': 'f(a.b not)\n',
    'a keyword argument': 'f(x=a not)\n',
    'a starred argument': 'f(*a not)\n',
    'a double-starred argument': 'f(**a not)\n',
    'before a comma': 'f(a not, b)\n',
    'before another not': 'f(a not not)\n',
    'before an operator': 'f(a not -)\n',
    'before lambda': 'f(a not lambda)\n',
    'before yield': 'f(a not yield)\n',
    'before a dot': 'x = a not.b\n',
    'before a name, outside brackets': 'x = a not b\n',
    'before a closing bracket on the next line': 'f(a not\n)\n',
    'before a closing bracket after a blank line': 'f(a not\n\n)\n',
    'before a semicolon': 'a not; b\n',
    'a list element': '[a not]\n',
    'a comprehension element': '[a not for x in y]\n',
    'a set element': 'x = {a not}\n',
    'a dict key': '{a not: 1}\n',
    'a dict value': '{1: a not}\n',
    'a subscript': 'a[b not]\n',
    'a group': '(a not)\n',
    'an expression statement': 'a not\n',
    'an assignment value': 'x = a not\n',
    'an assignment target': 'a not = 1\n',
    'an attribute assignment target': 'a.b not = 1\n',
    'an augmented assignment value': 'a += b not\n',
    'an annotation': 'x: int not = 1\n',
    'an if test': 'if a not:\n    pass\n',
    'a while test': 'while a not:\n    pass\n',
    'a with item': 'with a not: pass\n',
    'an except type': 'try:\n    pass\nexcept E not:\n    pass\n',
    'a return value': 'return a not\n',
    'an assert test': 'assert a not\n',
    'a raise value': 'raise a not\n',
    'a class base': 'class A(B not): pass\n',
    'a match subject': 'match a not:\n    case 1: pass\n',
    'the else of a conditional': 'x = a if b else c not\n',
    'a type alias value': 'type T = a not\n',
    'a lambda body': 'lambda: a not\n',
    'the operand of not': 'not a not\n',
    'after a not in': 'a not in b not\n',
    'a del target in a group': 'del (a not)\n',
    'a del target in a list': 'del [a not]\n',
    'a for target in a group': 'for (a not) in b: pass\n',
    'the legacy print in a call': 'f(print not)\n',
    'the legacy print statement': 'print not\n',
    'the legacy exec statement': 'exec not\n',
    # At the ``not``: CPython's first pass read no comparison before it.
    'a del target': 'del a not\n',
    'the second del target': 'del a, b not\n',
    'a del target before a comma': 'del a not, b\n',
    'an attribute del target': 'del a.b not\n',
    'a for target': 'for a not b: pass\n',
    'a for target before in': 'for a not in b: pass\n',
    'the second for target': 'for a, b not in c: pass\n',
    'an except as target': 'try:\n    pass\nexcept E as b not:\n    pass\n',
    'an except* as target': 'try:\n    pass\nexcept* E as b not:\n    pass\n',
    'a with as target': 'with a as b not: pass\n',
    'an import': 'import a not\n',
    'an import as name': 'import a as b not\n',
    'a from import': 'from a import b not\n',
    'a global name': 'global a not\n',
    'a lambda parameter': 'lambda a not: 0\n',
    'a def parameter': 'def f(a not): pass\n',
    'a case pattern': 'match x:\n    case a not: pass\n',
    'a starred assignment value': 'x = *a not,\n',
    'a starred list element': 'x = [*a not]\n',
    'after a power operator': 'x = a ** not\n',
    # Already right, and still: not in, is, is not, and the hints.
    'not in with nothing after': 'f(a not in)\n',
    'is with nothing after': 'f(a is)\n',
    'is not with nothing after': 'f(a is not)\n',
    'a missing comma before a not': 'f(a not b)\n',
    'a comprehension for target': '[x for a not in y]\n',
    'a not in an f-string': "f'{a not}'\n",
}

RESULTS = {name: error_of(src) for name, src in CASES.items()}

RESULTS['exec input with no newline'] = error_of('a not', 'exec')
RESULTS['eval input'] = error_of('a not', 'eval')
RESULTS['eval input, a call argument'] = error_of('f(a not)', 'eval')
RESULTS['single input'] = error_of('a not\n', 'single')
RESULTS['a call argument, rendered'] = rendered('f(a not)\n')


EXPECTED = {
    'a call argument': ('invalid syntax', 1, 8, 1, 9),
    'a call argument that is a number': ('invalid syntax', 1, 8, 1, 9),
    'a call argument that is a string': ('invalid syntax', 1, 10, 1, 11),
    'a call argument that is an attribute': ('invalid syntax', 1, 10, 1, 11),
    'a keyword argument': ('invalid syntax', 1, 10, 1, 11),
    'a starred argument': ('invalid syntax', 1, 9, 1, 10),
    'a double-starred argument': ('invalid syntax', 1, 10, 1, 11),
    'before a comma': ('invalid syntax', 1, 8, 1, 9),
    'before another not': ('invalid syntax', 1, 9, 1, 12),
    'before an operator': ('invalid syntax', 1, 9, 1, 10),
    'before lambda': ('invalid syntax', 1, 9, 1, 15),
    'before yield': ('invalid syntax', 1, 9, 1, 14),
    'before a dot': ('invalid syntax', 1, 10, 1, 11),
    'before a name, outside brackets': ('invalid syntax', 1, 11, 1, 12),
    'before a closing bracket on the next line': ('invalid syntax', 2, 1, 2, 2),
    'before a closing bracket after a blank line': ('invalid syntax', 3, 1, 3, 2),
    'before a semicolon': ('invalid syntax', 1, 6, 1, 7),
    'a list element': ('invalid syntax', 1, 7, 1, 8),
    'a comprehension element': ('invalid syntax', 1, 8, 1, 11),
    'a set element': ('invalid syntax', 1, 11, 1, 12),
    'a dict key': ('invalid syntax', 1, 7, 1, 8),
    'a dict value': ('invalid syntax', 1, 10, 1, 11),
    'a subscript': ('invalid syntax', 1, 8, 1, 9),
    'a group': ('invalid syntax', 1, 7, 1, 8),
    'an expression statement': ('invalid syntax', 1, 6, 1, 7),
    'an assignment value': ('invalid syntax', 1, 10, 1, 11),
    'an assignment target': ('invalid syntax', 1, 7, 1, 8),
    'an attribute assignment target': ('invalid syntax', 1, 9, 1, 10),
    'an augmented assignment value': ('invalid syntax', 1, 11, 1, 12),
    'an annotation': ('invalid syntax', 1, 12, 1, 13),
    'an if test': ('invalid syntax', 1, 9, 1, 10),
    'a while test': ('invalid syntax', 1, 12, 1, 13),
    'a with item': ('invalid syntax', 1, 11, 1, 12),
    'an except type': ('invalid syntax', 3, 13, 3, 14),
    'a return value': ('invalid syntax', 1, 13, 1, 14),
    'an assert test': ('invalid syntax', 1, 13, 1, 14),
    'a raise value': ('invalid syntax', 1, 12, 1, 13),
    'a class base': ('invalid syntax', 1, 14, 1, 15),
    'a match subject': ('invalid syntax', 1, 12, 1, 13),
    'the else of a conditional': ('invalid syntax', 1, 22, 1, 23),
    'a type alias value': ('invalid syntax', 1, 15, 1, 16),
    'a lambda body': ('invalid syntax', 1, 14, 1, 15),
    'the operand of not': ('invalid syntax', 1, 10, 1, 11),
    'after a not in': ('invalid syntax', 1, 15, 1, 16),
    'a del target in a group': ('invalid syntax', 1, 11, 1, 12),
    'a del target in a list': ('invalid syntax', 1, 11, 1, 12),
    'a for target in a group': ('invalid syntax', 1, 11, 1, 12),
    'the legacy print in a call': ('invalid syntax', 1, 12, 1, 13),
    'the legacy print statement': ('invalid syntax', 1, 10, 1, 11),
    'the legacy exec statement': ('invalid syntax', 1, 9, 1, 10),
    'a del target': ('invalid syntax', 1, 7, 1, 10),
    'the second del target': ('invalid syntax', 1, 10, 1, 13),
    'a del target before a comma': ('invalid syntax', 1, 7, 1, 10),
    'an attribute del target': ('invalid syntax', 1, 9, 1, 12),
    'a for target': ('invalid syntax', 1, 7, 1, 10),
    'a for target before in': ('invalid syntax', 1, 7, 1, 10),
    'the second for target': ('invalid syntax', 1, 10, 1, 13),
    'an except as target': ('invalid syntax', 3, 15, 3, 18),
    'an except* as target': ('invalid syntax', 3, 16, 3, 19),
    'a with as target': ('invalid syntax', 1, 13, 1, 16),
    'an import': ('invalid syntax', 1, 10, 1, 13),
    'an import as name': ('cannot use name as import target', 1, 13, 1, 14),
    'a from import': ('invalid syntax', 1, 17, 1, 20),
    'a global name': ('invalid syntax', 1, 10, 1, 13),
    'a lambda parameter': ('invalid syntax', 1, 10, 1, 13),
    'a def parameter': ('invalid syntax', 1, 9, 1, 12),
    'a case pattern': ('invalid syntax', 2, 12, 2, 15),
    'a starred assignment value': ('invalid syntax', 1, 8, 1, 11),
    'a starred list element': ('invalid syntax', 1, 9, 1, 12),
    'after a power operator': ('invalid syntax', 1, 10, 1, 13),
    'not in with nothing after': ('invalid syntax', 1, 11, 1, 12),
    'is with nothing after': ('invalid syntax', 1, 7, 1, 8),
    'is not with nothing after': ('invalid syntax', 1, 11, 1, 12),
    'a missing comma before a not': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 10),
    'a comprehension for target': ("'in' expected after for-loop variables", 1, 10, 1, 13),
    'a not in an f-string': ("f-string: expecting '=', or '!', or ':', or '}'", 1, 6, 1, 9),
    'exec input with no newline': ('invalid syntax', 1, 6, 1, 7),
    'eval input': ('invalid syntax', 1, 0, 1, 0),
    'eval input, a call argument': ('invalid syntax', 1, 8, 1, 9),
    'single input': ('invalid syntax', 1, 6, 1, 7),
    'a call argument, rendered': ['    f(a not)\n', '           ^\n'],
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
