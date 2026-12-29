"""A walrus where CPython's grammar has an ``expression``.

PEP 572 lets ``:=`` stand only where the grammar says ``named_expression``.
Several operands inside brackets are plain ``expression`` (Grammar/python.gram,
3.14), so no walrus stands in them, however many brackets are around:

    '*' expression  and  '**' expression     a call's unpacked arguments
    starred_expression: '*' expression       a subscript's starred element
    slice: [expression] ':' [expression] [':' [expression]]
    kvpair: expression ':' expression        a dict display's keys and values
    default: '=' expression                  a parameter's default
    'yield' 'from' expression | 'yield' [star_expressions]

Grail parsed each with whatever walrus permission the brackets around it
gave, so inside parentheses, brackets or braces it compiled every one (#3454).
Without that permission a ``*`` operand was ``Invalid star expression``, and a
walrus in a comprehension's iterable was located a character short.

Three shapes have errors of their own:
- a bare walrus is the subscript's (or the set display's) named_expression,
  so the colon after it is the error: ``a[x := 1:2]``, ``{x := 1: 2}``;
- after a dict display's first pair, a key followed by ``:=`` is CPython's
  invalid_kvpair: ``':' expected after dictionary key``, on the key's last
  character.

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
    # Where a walrus does stand: these compile.
    'a positional argument': 'x = (f(x := 1))\n',
    'a parenthesized star operand': 'x = (f(*(x := [1])))\n',
    'a parenthesized double-star operand': 'x = (f(**(x := {})))\n',
    'a bare subscript': 'x = a[x := 1]\n',
    'a subscript element after a comma': 'x = a[1, x := 2]\n',
    'a parenthesized slice bound': 'x = a[1:(x := 2)]\n',
    'a set display element': 'x = {x := 1}\n',
    'a parenthesized first dict key': 'x = {(x := 1): 2}\n',
    'a parenthesized later dict key': 'x = {1: 2, (x := 3): 4}\n',
    'a parenthesized dict value': 'x = {1: (x := 2)}\n',
    'a parenthesized lambda default': 'x = (lambda a=(x := 1): a)\n',
    'a parenthesized yield operand': 'def f():\n x = (yield (x := 1))\n',
    'a parenthesized comprehension iterable': 'x = [y for y in (x := [1])]\n',
    'a comprehension condition, parenthesized': 'x = [y for y in a if (x := y)]\n',
    # A call's unpacked arguments.
    'a star operand in parentheses': 'x = (f(*x := 1))\n',
    'a double-star operand in parentheses': 'x = (f(**x := 1))\n',
    'a star operand': 'f(*x := 1)\n',
    'a star operand, an attribute': 'f(*a.b := 1)\n',
    'a star operand after an argument': 'f(a, *x := 1)\n',
    'a star operand after a keyword': 'f(k=1, *x := 1)\n',
    'a star operand, a walrus chain': 'x = (f(*x := y := 2))\n',
    # A subscript.
    'a starred subscript element': 'a[*x := 1]\n',
    'a starred subscript element after a comma': 'x = a[1, *x := 1]\n',
    'an upper bound': 'x = a[1:x := 1]\n',
    'an upper bound, an attribute': 'x = a[1:a.b := 1]\n',
    'a step': 'x = a[::x := 1]\n',
    'a step after both bounds': 'x = a[1:2:x := 1]\n',
    'a first bound': 'x = a[x := 1:2]\n',
    'a first bound, no upper': 'x = a[x := 1:]\n',
    'a first bound after a comma': 'x = a[1, x := 1:2]\n',
    # A dict display.
    'a dict value': 'x = {1: x := 1}\n',
    'a dict value, an attribute': 'x = {1: a.b := 1}\n',
    'a later dict value': 'x = {1: 2, 3: x := 1}\n',
    'a dict value after an unpacking': 'x = {**a, 1: x := 1}\n',
    'a first dict key': 'x = {x := 1: 2}\n',
    'a later dict key': 'x = {1: 2, x := 1: 3}\n',
    'a later dict key, an attribute': 'x = {1: 2, a.b := 1: 3}\n',
    'a later dict key, parenthesized name': 'x = {1: 2, (x) := 1: 3}\n',
    'a later dict key, a call': 'x = {1: 2, f() := 1: 3}\n',
    'a later dict key, no colon after': 'x = {1: 2, x := 1}\n',
    'a dict key after an unpacking': 'x = {**a, x := 1: 2}\n',
    # A parameter's default.
    'a lambda default': 'x = (lambda a=x := 1: 1)\n',
    'a lambda default after a parameter': 'x = (lambda a, b=x := 1: 1)\n',
    'a keyword-only lambda default': 'x = (lambda *, a=x := 1: 1)\n',
    'a lambda default, an attribute': 'x = (lambda a=a.b := 1: 1)\n',
    'a def default': 'def f(a=x := 1): pass\n',
    # A yield's operand.
    'a yield operand': 'def f():\n x = (yield x := 1)\n',
    'a yield operand after a comma': 'def f():\n x = (yield 1, x := 1)\n',
    'a yield from operand': 'def f():\n x = (yield from x := 1)\n',
    'a yield operand, an attribute': 'def f():\n x = (yield a.b := 1)\n',
    'a yield in a list': 'def f():\n x = [(yield x := 1)]\n',
    # A comprehension's iterable: located over the whole ``:=``.
    'a list comprehension iterable': 'x = [y for y in x := 1]\n',
    'a generator expression iterable': 'x = (y for y in x := 1)\n',
    'a set comprehension iterable': 'x = {y for y in x := 1}\n',
    'a dict comprehension iterable': 'x = {y: y for y in x := 1}\n',
    'an async comprehension iterable': 'x = [y async for y in x := 1]\n',
    'a second for clause iterable': 'x = [y for z in a for y in x := z]\n',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}


def f(*args, **kwargs):
    return [list(args), sorted(kwargs)]


def run_time():
    a = [10, 20, 30, 40]
    first = f(*(n := [1, 2]), **(k := {'p': 3}))
    sliced = a[1:(m := 3)]
    d = {1: (v := 5), (w := 'b'): 6}
    defaults = (lambda p=(q := 7): p)()
    return [first, n, k, sliced, m, d, v, w, defaults, q]


RESULTS['a parenthesized walrus binds in each of these operands'] = run_time()


EXPECTED = {
    'a positional argument': 'compiled',
    'a parenthesized star operand': 'compiled',
    'a parenthesized double-star operand': 'compiled',
    'a bare subscript': 'compiled',
    'a subscript element after a comma': 'compiled',
    'a parenthesized slice bound': 'compiled',
    'a set display element': 'compiled',
    'a parenthesized first dict key': 'compiled',
    'a parenthesized later dict key': 'compiled',
    'a parenthesized dict value': 'compiled',
    'a parenthesized lambda default': 'compiled',
    'a parenthesized yield operand': 'compiled',
    'a parenthesized comprehension iterable': ('SyntaxError', 'assignment expression cannot be used in a comprehension iterable expression', 1, 18, 1, 26),
    'a comprehension condition, parenthesized': 'compiled',
    'a star operand in parentheses': ('SyntaxError', 'invalid syntax', 1, 11, 1, 13),
    'a double-star operand in parentheses': ('SyntaxError', 'invalid syntax', 1, 12, 1, 14),
    'a star operand': ('SyntaxError', 'invalid syntax', 1, 6, 1, 8),
    'a star operand, an attribute': ('SyntaxError', 'invalid syntax', 1, 8, 1, 10),
    'a star operand after an argument': ('SyntaxError', 'invalid syntax', 1, 9, 1, 11),
    'a star operand after a keyword': ('SyntaxError', 'invalid syntax', 1, 11, 1, 13),
    'a star operand, a walrus chain': ('SyntaxError', 'invalid syntax', 1, 11, 1, 13),
    'a starred subscript element': ('SyntaxError', 'invalid syntax', 1, 6, 1, 8),
    'a starred subscript element after a comma': ('SyntaxError', 'invalid syntax', 1, 13, 1, 15),
    'an upper bound': ('SyntaxError', 'invalid syntax', 1, 11, 1, 13),
    'an upper bound, an attribute': ('SyntaxError', 'invalid syntax', 1, 13, 1, 15),
    'a step': ('SyntaxError', 'invalid syntax', 1, 11, 1, 13),
    'a step after both bounds': ('SyntaxError', 'invalid syntax', 1, 13, 1, 15),
    'a first bound': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'a first bound, no upper': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'a first bound after a comma': ('SyntaxError', 'invalid syntax', 1, 16, 1, 17),
    'a dict value': ('SyntaxError', 'invalid syntax', 1, 11, 1, 13),
    'a dict value, an attribute': ('SyntaxError', 'invalid syntax', 1, 13, 1, 15),
    'a later dict value': ('SyntaxError', 'invalid syntax', 1, 17, 1, 19),
    'a dict value after an unpacking': ('SyntaxError', 'invalid syntax', 1, 16, 1, 18),
    'a first dict key': ('SyntaxError', 'invalid syntax', 1, 12, 1, 13),
    'a later dict key': ('SyntaxError', "':' expected after dictionary key", 1, 12, 1, 0),
    'a later dict key, an attribute': ('SyntaxError', "':' expected after dictionary key", 1, 14, 1, 0),
    'a later dict key, parenthesized name': ('SyntaxError', "':' expected after dictionary key", 1, 13, 1, 0),
    'a later dict key, a call': ('SyntaxError', "':' expected after dictionary key", 1, 14, 1, 0),
    'a later dict key, no colon after': ('SyntaxError', "':' expected after dictionary key", 1, 12, 1, 0),
    'a dict key after an unpacking': ('SyntaxError', "':' expected after dictionary key", 1, 11, 1, 0),
    'a lambda default': ('SyntaxError', 'invalid syntax', 1, 17, 1, 19),
    'a lambda default after a parameter': ('SyntaxError', 'invalid syntax', 1, 20, 1, 22),
    'a keyword-only lambda default': ('SyntaxError', 'invalid syntax', 1, 20, 1, 22),
    'a lambda default, an attribute': ('SyntaxError', 'invalid syntax', 1, 19, 1, 21),
    'a def default': ('SyntaxError', 'invalid syntax', 1, 11, 1, 13),
    'a yield operand': ('SyntaxError', 'invalid syntax', 2, 15, 2, 17),
    'a yield operand after a comma': ('SyntaxError', 'invalid syntax', 2, 18, 2, 20),
    'a yield from operand': ('SyntaxError', 'invalid syntax', 2, 20, 2, 22),
    'a yield operand, an attribute': ('SyntaxError', 'invalid syntax', 2, 17, 2, 19),
    'a yield in a list': ('SyntaxError', 'invalid syntax', 2, 16, 2, 18),
    'a list comprehension iterable': ('SyntaxError', 'invalid syntax', 1, 19, 1, 21),
    'a generator expression iterable': ('SyntaxError', 'invalid syntax', 1, 19, 1, 21),
    'a set comprehension iterable': ('SyntaxError', 'invalid syntax', 1, 19, 1, 21),
    'a dict comprehension iterable': ('SyntaxError', 'invalid syntax', 1, 22, 1, 24),
    'an async comprehension iterable': ('SyntaxError', 'invalid syntax', 1, 25, 1, 27),
    'a second for clause iterable': ('SyntaxError', 'invalid syntax', 1, 30, 1, 32),
    'a parenthesized walrus binds in each of these operands': [[[1, 2], ['p']], [1, 2], {'p': 3}, [20, 30], 3, {1: 5, 'b': 6}, 5, 'b', 7, 7],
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
