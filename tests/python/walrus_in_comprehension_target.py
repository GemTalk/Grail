"""Assignment expressions in and around a comprehension's targets (#3725).

CPython's symbol table visits a comprehension's targets before its conditions
and its element, and refuses a name that an assignment expression has bound
outside the comprehension: ``[a for (b := c)[1] in z]``.  Grail looked for
assignment expressions only in the iterables, the conditions and the element,
so one inside a target compiled.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def error_of(src, mode='exec'):
    try:
        compile(src + '\n', '<test>', mode)
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)
    return 'compiled'


CASES = {
    # In a target.
    '[a for (b := c)[1] in z]': '[a for (b := c)[1] in z]',
    '[a for (b := c).x in z]': '[a for (b := c).x in z]',
    '[a for b[(c := 1)] in z]': '[a for b[(c := 1)] in z]',
    '[a for f(b := c).x in z]': '[a for f(b := c).x in z]',
    '[a for x, m[(b := c)] in z]': '[a for x, m[(b := c)] in z]',
    '{a for (b := c).x in z}': '{a for (b := c).x in z}',
    '{a: 1 for (b := c).x in z}': '{a: 1 for (b := c).x in z}',
    '(a for (b := c).x in z)': '(a for (b := c).x in z)',
    '[a for x in y for (b := c).x in z]': '[a for x in y for (b := c).x in z]',
    'def f():\n  return [a for (b := c).x in z]': 'def f():\n  return [a for (b := c).x in z]',
    '[[a for (b := c).x in z] for x in y]': '[[a for (b := c).x in z] for x in y]',
    # Over the variable of a comprehension.
    '[a for b, (b := c).x in z]': '[a for b, (b := c).x in z]',
    '[[a for (b := c).x in z] for b in y]': '[[a for (b := c).x in z] for b in y]',
    '[a for b in y for (b := c).x in z]': '[a for b in y for (b := c).x in z]',
    # In a class body the class refuses it first, over the name.
    'class C:\n  [a for (b := c)[1] in z]': 'class C:\n  [a for (b := c)[1] in z]',
    'class C:\n  [(b := c) for x in z]': 'class C:\n  [(b := c) for x in z]',
    'class C:\n  [x for x in z if [y for y in x if (b := y)]]': 'class C:\n  [x for x in z if [y for y in x if (b := y)]]',
    # A target that only reads a name bound outside.
    '[a for x in y if (b := 1) for m[b] in z]': '[a for x in y if (b := 1) for m[b] in z]',
    '[a for x in y if (b := 1) for b in z]': '[a for x in y if (b := 1) for b in z]',
    '[(b := 1) for m[b] in z if (b := 2)]': '[(b := 1) for m[b] in z if (b := 2)]',
    # In a scope of its own, or outside the comprehension.
    '[a for (lambda: (b := c)).x in z]': '[a for (lambda: (b := c)).x in z]',
    '[a for m[(lambda q=(b := c): 1)] in z]': '[a for m[(lambda q=(b := c): 1)] in z]',
    '[lambda: (x := c) for x in y]': '[lambda: (x := c) for x in y]',
    '[(lambda: [(x := c) for d in e]) for x in y]': '[(lambda: [(x := c) for d in e]) for x in y]',
    '[a for m[[(b := d) for d in e][0]] in z]': '[a for m[[(b := d) for d in e][0]] in z]',
    'class C:\n  [lambda: (b := c) for x in z]': 'class C:\n  [lambda: (b := c) for x in z]',
    'class C:\n  [lambda q=(b := c): 1 for x in z]': 'class C:\n  [lambda q=(b := c): 1 for x in z]',
    'class C:\n  def f(self): return [(b := c) for x in z]': 'class C:\n  def f(self): return [(b := c) for x in z]',
    'for (b := c)[1] in z: pass': 'for (b := c)[1] in z: pass',
    '(b := c)[1] = 2': '(b := c)[1] = 2',
    # The rules as they were.
    '[a for x in (b := c)]': '[a for x in (b := c)]',
    '[a for x in y for z in (b := c)]': '[a for x in y for z in (b := c)]',
    '[a for x in (lambda: (b := c))]': '[a for x in (lambda: (b := c))]',
    '[(x := 1) for x in y]': '[(x := 1) for x in y]',
    '[a for x in y if (x := 1)]': '[a for x in y if (x := 1)]',
    '{(x := 1): 2 for x in y}': '{(x := 1): 2 for x in y}',
    '{1: (x := 1) for x in y}': '{1: (x := 1) for x in y}',
    '{(x := 1): (y := 2) for x, y in z}': '{(x := 1): (y := 2) for x, y in z}',
    '[(b := c) for x in y]': '[(b := c) for x in y]',
}

RESULTS = {k: error_of(v) for k, v in CASES.items()}

EXPECTED = {
    '[a for (b := c)[1] in z]': ('SyntaxError', "comprehension inner loop cannot rebind assignment expression target 'b'", 1, 9, 1, 10),
    '[a for (b := c).x in z]': ('SyntaxError', "comprehension inner loop cannot rebind assignment expression target 'b'", 1, 9, 1, 10),
    '[a for b[(c := 1)] in z]': ('SyntaxError', "comprehension inner loop cannot rebind assignment expression target 'c'", 1, 11, 1, 12),
    '[a for f(b := c).x in z]': ('SyntaxError', "comprehension inner loop cannot rebind assignment expression target 'b'", 1, 10, 1, 11),
    '[a for x, m[(b := c)] in z]': ('SyntaxError', "comprehension inner loop cannot rebind assignment expression target 'b'", 1, 14, 1, 15),
    '{a for (b := c).x in z}': ('SyntaxError', "comprehension inner loop cannot rebind assignment expression target 'b'", 1, 9, 1, 10),
    '{a: 1 for (b := c).x in z}': ('SyntaxError', "comprehension inner loop cannot rebind assignment expression target 'b'", 1, 12, 1, 13),
    '(a for (b := c).x in z)': ('SyntaxError', "comprehension inner loop cannot rebind assignment expression target 'b'", 1, 9, 1, 10),
    '[a for x in y for (b := c).x in z]': ('SyntaxError', "comprehension inner loop cannot rebind assignment expression target 'b'", 1, 20, 1, 21),
    'def f():\n  return [a for (b := c).x in z]': ('SyntaxError', "comprehension inner loop cannot rebind assignment expression target 'b'", 2, 18, 2, 19),
    '[[a for (b := c).x in z] for x in y]': ('SyntaxError', "comprehension inner loop cannot rebind assignment expression target 'b'", 1, 10, 1, 11),
    '[a for b, (b := c).x in z]': ('SyntaxError', "assignment expression cannot rebind comprehension iteration variable 'b'", 1, 12, 1, 13),
    '[[a for (b := c).x in z] for b in y]': ('SyntaxError', "assignment expression cannot rebind comprehension iteration variable 'b'", 1, 10, 1, 11),
    '[a for b in y for (b := c).x in z]': ('SyntaxError', "assignment expression cannot rebind comprehension iteration variable 'b'", 1, 20, 1, 21),
    'class C:\n  [a for (b := c)[1] in z]': ('SyntaxError', 'assignment expression within a comprehension cannot be used in a class body', 2, 11, 2, 12),
    'class C:\n  [(b := c) for x in z]': ('SyntaxError', 'assignment expression within a comprehension cannot be used in a class body', 2, 5, 2, 6),
    'class C:\n  [x for x in z if [y for y in x if (b := y)]]': ('SyntaxError', 'assignment expression within a comprehension cannot be used in a class body', 2, 38, 2, 39),
    '[a for x in y if (b := 1) for m[b] in z]': ('SyntaxError', "comprehension inner loop cannot rebind assignment expression target 'b'", 1, 33, 1, 34),
    '[a for x in y if (b := 1) for b in z]': ('SyntaxError', "comprehension inner loop cannot rebind assignment expression target 'b'", 1, 31, 1, 32),
    '[(b := 1) for m[b] in z if (b := 2)]': ('SyntaxError', "assignment expression cannot rebind comprehension iteration variable 'b'", 1, 3, 1, 4),
    '[a for (lambda: (b := c)).x in z]': 'compiled',
    '[a for m[(lambda q=(b := c): 1)] in z]': ('SyntaxError', "comprehension inner loop cannot rebind assignment expression target 'b'", 1, 21, 1, 22),
    '[lambda: (x := c) for x in y]': 'compiled',
    '[(lambda: [(x := c) for d in e]) for x in y]': 'compiled',
    '[a for m[[(b := d) for d in e][0]] in z]': 'compiled',
    'class C:\n  [lambda: (b := c) for x in z]': 'compiled',
    'class C:\n  [lambda q=(b := c): 1 for x in z]': ('SyntaxError', 'assignment expression within a comprehension cannot be used in a class body', 2, 14, 2, 15),
    'class C:\n  def f(self): return [(b := c) for x in z]': 'compiled',
    'for (b := c)[1] in z: pass': 'compiled',
    '(b := c)[1] = 2': 'compiled',
    '[a for x in (b := c)]': ('SyntaxError', 'assignment expression cannot be used in a comprehension iterable expression', 1, 14, 1, 20),
    '[a for x in y for z in (b := c)]': ('SyntaxError', 'assignment expression cannot be used in a comprehension iterable expression', 1, 25, 1, 31),
    '[a for x in (lambda: (b := c))]': ('SyntaxError', 'assignment expression cannot be used in a comprehension iterable expression', 1, 23, 1, 29),
    '[(x := 1) for x in y]': ('SyntaxError', "assignment expression cannot rebind comprehension iteration variable 'x'", 1, 3, 1, 4),
    '[a for x in y if (x := 1)]': ('SyntaxError', "assignment expression cannot rebind comprehension iteration variable 'x'", 1, 19, 1, 20),
    '{(x := 1): 2 for x in y}': ('SyntaxError', "assignment expression cannot rebind comprehension iteration variable 'x'", 1, 3, 1, 4),
    '{1: (x := 1) for x in y}': ('SyntaxError', "assignment expression cannot rebind comprehension iteration variable 'x'", 1, 6, 1, 7),
    '{(x := 1): (y := 2) for x, y in z}': ('SyntaxError', "assignment expression cannot rebind comprehension iteration variable 'y'", 1, 13, 1, 14),
    '[(b := c) for x in y]': 'compiled',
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
