"""A starred expression is no keyword argument's value and no parameter's default.

A keyword's value and a default are CPython's ``expression``, which has no
starred form, so ``f(x=*b)``, ``class C(x=*b)``, ``def f(a=*b)`` and ``lambda
a=*b: 0`` are invalid syntax at the ``*``.  Grail compiled every one of them
and failed only when the call ran, with ``TypeError: *-unpack in call sites is
not yet supported`` (#3269).  A later error then took the first one's place:
``f(x=*b, c)`` was "positional argument follows keyword argument".

A parenthesized tuple is a value like any other, and a starred argument or
parameter is still fine where the grammar has one.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def outcome(src):
    try:
        compile(src, '<fixture>', 'exec')
        return 'compiled'
    except SyntaxError as e:
        return (e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)


SOURCES = {
    'a keyword value': 'f(x=*b)\n',
    'a later keyword value': 'f(a, x=*b)\n',
    'a keyword value before a starred argument': 'f(x=*b, *c)\n',
    'a keyword value before a positional argument': 'f(x=*b, c)\n',
    'a keyword value running on into a comprehension': 'f(x=*b for x in y)\n',
    'a keyword value of a called call': 'f(x=*b)(1)\n',
    'a decorator keyword value': '@f(x=*b)\ndef g(): pass\n',
    'a class keyword': 'class C(x=*b): pass\n',
    'a default': 'def f(a=*b): pass\n',
    'a keyword-only default': 'def f(*, a=*b): pass\n',
    'a default running on': 'def f(a=*b c): pass\n',
    'a default before another parameter': 'def f(a=*b, c=1): pass\n',
    'an async def default': 'async def f(a=*b): pass\n',
    'a lambda default': 'lambda a=*b: 0\n',
    'a lambda keyword-only default': 'lambda *, a=*b: 0\n',
    'a keyword value on a later line': 'f(\n    x=1,\n    y=*b,\n)\n',
    'a parenthesized tuple as a keyword value': 'f(x=(*b,))\n',
    'a parenthesized tuple as a default': 'def f(a=(*b,)): pass\n',
    'a list display as a default': 'lambda a=[*b]: 0\n',
    'a starred argument after a keyword': 'f(x=1, *b)\n',
    'a double-starred argument': 'f(x=1, **b)\n',
    'a starred parameter before a default': 'def f(*a, b=1): pass\n',
    'a lambda starred parameter before a default': 'lambda *a, b=1: 0\n',
}

RESULTS = {k: outcome(v) for k, v in SOURCES.items()}


EXPECTED = {
    'a keyword value': ('invalid syntax', 1, 5, 1, 6),
    'a later keyword value': ('invalid syntax', 1, 8, 1, 9),
    'a keyword value before a starred argument': ('invalid syntax', 1, 5, 1, 6),
    'a keyword value before a positional argument': ('invalid syntax', 1, 5, 1, 6),
    'a keyword value running on into a comprehension': ('invalid syntax', 1, 5, 1, 6),
    'a keyword value of a called call': ('invalid syntax', 1, 5, 1, 6),
    'a decorator keyword value': ('invalid syntax', 1, 6, 1, 7),
    'a class keyword': ('invalid syntax', 1, 11, 1, 12),
    'a default': ('invalid syntax', 1, 9, 1, 10),
    'a keyword-only default': ('invalid syntax', 1, 12, 1, 13),
    'a default running on': ('invalid syntax', 1, 9, 1, 10),
    'a default before another parameter': ('invalid syntax', 1, 9, 1, 10),
    'an async def default': ('invalid syntax', 1, 15, 1, 16),
    'a lambda default': ('invalid syntax', 1, 10, 1, 11),
    'a lambda keyword-only default': ('invalid syntax', 1, 13, 1, 14),
    'a keyword value on a later line': ('invalid syntax', 3, 7, 3, 8),
    'a parenthesized tuple as a keyword value': 'compiled',
    'a parenthesized tuple as a default': 'compiled',
    'a list display as a default': 'compiled',
    'a starred argument after a keyword': 'compiled',
    'a double-starred argument': 'compiled',
    'a starred parameter before a default': 'compiled',
    'a lambda starred parameter before a default': 'compiled',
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
