"""The Python 2 hint for print and exec is given wherever an expression can
stand, not only at the start of a statement.

CPython's "Missing parentheses in call to 'print'. Did you mean print(...)?"
comes from ``invalid_legacy_expression``, an alternative of ``expression``:

    a=NAME !'(' b=star_expressions

so ``f(print y)``, ``[print y]`` and ``x = print y`` get it, from the name to
the end of ``b``.  Grail gave it only for a statement that starts with print
or exec, and plain ``invalid syntax`` at the token after the name everywhere
else (#3176).

``b`` is the longest run of expressions that parses, so ``f(print y, z)`` ends
after ``z``.  Where the whole run does not parse, a PEG parse backs off to a
shorter one: ``f(print y.)`` blames ``print y``.  An error CPython names inside
``b`` comes first: ``f(print y z)`` is the missing comma between ``y`` and
``z``, and ``print y if c`` a conditional with no else.

Two cases are left out.  ``f(print not)`` places its plain ``invalid syntax``
at the ``not``, where CPython places it after (#3213).  And CPython reports
``f(print y if c else d e)`` with the hint, not the missing comma between ``d``
and ``e``: the parse of ``d`` is memoized from an earlier attempt that had the
missing-comma rule switched off, which Grail does not reproduce.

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
    # Wherever an expression can stand.
    'a call argument': 'f(print y)\n',
    'exec as a call argument': 'f(exec y)\n',
    'a later call argument': 'f(a, print y)\n',
    'a keyword argument value': 'f(a=print y)\n',
    'a starred argument': 'f(*print y)\n',
    'a double-starred argument': 'f(**print y)\n',
    'a list element': '[print y]\n',
    'a group': '(print x)\n',
    'a set element': '{print x}\n',
    'a dict value': '{1: print x}\n',
    'a subscript': 'x[print y]\n',
    'an assignment value': 'x = print y\n',
    'a lambda body': 'lambda: print x\n',
    'a yield value': 'def g():\n    x = (yield print y)\n',
    'an if test': 'if print x: pass\n',
    'a return value': 'def g():\n    return print x\n',
    'an assert test': 'assert print x\n',
    'a del target': 'del print x\n',
    'a for iterable': 'for x in print y: pass\n',
    'a with item': 'with print x: pass\n',
    'an f-string field': 'f"{print y}"\n',
    'a call, then another name': 'f(print y) z\n',
    # How far b runs.
    'b is a tuple': 'f(print y, z)\n',
    'b has a trailing comma': 'f(print y,)\n',
    'b has a starred element': 'f(print y, *z)\n',
    'b is a string': 'f(print "x")\n',
    'b is two strings': 'f(print "a" "b")\n',
    'b is a soft keyword': 'f(print match)\n',
    'b is a set display': 'f(print {1})\n',
    'b is a not': 'f(print not y)\n',
    'b is a lambda': 'f(print lambda: 0)\n',
    'b is an await': 'async def g():\n    f(print await x)\n',
    'b is a conditional': 'f(print y if c else d)\n',
    'b is an attribute': 'f(print y.z)\n',
    'b is an inversion': 'f(print ~y)\n',
    'b on the next line': 'f(print\n  y)\n',
    'b, then a newline in the call': 'f(print y\n  )\n',
    'b, then a for': 'f(print y for y in z)\n',
    'b, then a walrus': 'f(print y := 1)\n',
    'b, then a colon': 'f(print y: 1)\n',
    'b, then a call': 'f(print y)(z)\n',
    'b stops before a dangling dot': 'f(print y.)\n',
    'b stops before a dangling operator': 'f(print y +)\n',
    # An error inside b comes first.
    'a missing comma inside b': 'f(print y z)\n',
    'a missing comma after a number': 'f(print 1 2)\n',
    'a missing comma among three names': 'f(print y z w)\n',
    "a missing comma in b's second element": 'f(print y, z w)\n',
    'a missing comma after exec': 'f(exec y z)\n',
    'a conditional with no else': 'f(print y if c)\n',
    'an else with no expression': 'f(print 1 if 2 else)\n',
    'a statement whose conditional has no else': 'print y if c\n',
    # No hint.
    'print alone': 'f(print)\n',
    'exec alone': 'f(exec)\n',
    'print, then a comma': 'f(print, y)\n',
    'print minus one': 'f(print -1)\n',
    'print times x': 'f(print *x)\n',
    'print subscripted': 'f(print [1])\n',
    'print shifted, the Python 2 redirect': 'f(print >>sys.stderr)\n',
    'print, then a group on the next line': 'f(print (y)\n)\n',
    'a comprehension iterable': '[a for a in print y]\n',
    'print, then a bare lambda': 'f(print lambda)\n',
    'print, then yield': 'f(print yield)\n',
    'a capitalized Print': 'f(Print y)\n',
    'a longer name': 'f(execs y)\n',
    'not before print': 'f(not print y)\n',
    'a sum ending in print': 'f(x + print y)\n',
    'an attribute of print': 'f(print.x y)\n',
    'print called with a group': 'f(print (x) y)\n',
    # A statement, as before.
    'a statement': 'print x\n',
    'a statement with a tuple': 'print x, y\n',
    'an exec statement': 'exec "code"\n',
    'a statement, then a bare lambda': 'print lambda\n',
    'a statement whose first atom fails': 'print {1:(foo.)}\n',
}

RESULTS = {name: error_of(src) for name, src in CASES.items()}

RESULTS['a call argument, rendered'] = rendered('f(print y)\n')


EXPECTED = {
    'a call argument': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 10),
    'exec as a call argument': ("Missing parentheses in call to 'exec'. Did you mean exec(...)?", 1, 3, 1, 9),
    'a later call argument': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 6, 1, 13),
    'a keyword argument value': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 5, 1, 12),
    'a starred argument': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 4, 1, 11),
    'a double-starred argument': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 5, 1, 12),
    'a list element': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 2, 1, 9),
    'a group': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 2, 1, 9),
    'a set element': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 2, 1, 9),
    'a dict value': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 5, 1, 12),
    'a subscript': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 10),
    'an assignment value': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 5, 1, 12),
    'a lambda body': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 9, 1, 16),
    'a yield value': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 2, 16, 2, 23),
    'an if test': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 4, 1, 11),
    'a return value': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 2, 12, 2, 19),
    'an assert test': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 8, 1, 15),
    'a del target': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 5, 1, 12),
    'a for iterable': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 10, 1, 17),
    'a with item': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 6, 1, 13),
    'an f-string field': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 4, 1, 11),
    'a call, then another name': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 10),
    'b is a tuple': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 13),
    'b has a trailing comma': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 11),
    'b has a starred element': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 14),
    'b is a string': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 12),
    'b is two strings': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 16),
    'b is a soft keyword': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 14),
    'b is a set display': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 12),
    'b is a not': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 14),
    'b is a lambda': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 18),
    'b is an await': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 2, 7, 2, 20),
    'b is a conditional': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 22),
    'b is an attribute': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 12),
    'b is an inversion': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 11),
    'b on the next line': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 2, 4),
    'b, then a newline in the call': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 10),
    'b, then a for': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 10),
    'b, then a walrus': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 10),
    'b, then a colon': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 10),
    'b, then a call': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 10),
    'b stops before a dangling dot': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 10),
    'b stops before a dangling operator': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 3, 1, 10),
    'a missing comma inside b': ('invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12),
    'a missing comma after a number': ('invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12),
    'a missing comma among three names': ('invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12),
    "a missing comma in b's second element": ('invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 15),
    'a missing comma after exec': ('invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11),
    'a conditional with no else': ("expected 'else' after 'if' expression", 1, 9, 1, 15),
    'an else with no expression': ("expected expression after 'else', but statement is given", 1, 20, 1, 21),
    'a statement whose conditional has no else': ("expected 'else' after 'if' expression", 1, 7, 1, 13),
    'print alone': 'compiled',
    'exec alone': 'compiled',
    'print, then a comma': 'compiled',
    'print minus one': 'compiled',
    'print times x': 'compiled',
    'print subscripted': 'compiled',
    'print shifted, the Python 2 redirect': 'compiled',
    'print, then a group on the next line': 'compiled',
    'a comprehension iterable': ('invalid syntax', 1, 19, 1, 20),
    'print, then a bare lambda': ('invalid syntax', 1, 9, 1, 15),
    'print, then yield': ('invalid syntax', 1, 9, 1, 14),
    'a capitalized Print': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 10),
    'a longer name': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 10),
    'not before print': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 14),
    'a sum ending in print': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 14),
    'an attribute of print': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 12),
    'print called with a group': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 14),
    'a statement': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 8),
    'a statement with a tuple': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 1, 1, 11),
    'an exec statement': ("Missing parentheses in call to 'exec'. Did you mean exec(...)?", 1, 1, 1, 12),
    'a statement, then a bare lambda': ('invalid syntax', 1, 7, 1, 13),
    'a statement whose first atom fails': ('invalid syntax', 1, 7, 1, 8),
    'a call argument, rendered': ['    f(print y)\n', '      ^^^^^^^\n'],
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
