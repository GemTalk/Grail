"""A starred expression stands only where CPython's grammar names one.

CPython admits ``*x`` in star_expressions (an assignment's value, a return,
a yield, a for loop's iterable), in a display's elements, in a call's
arguments, in a subscript and as a star target -- and nowhere else.  Grail's
parseAtom read a starred operand wherever an atom may stand, so a star in any
other place compiled and failed only when it ran, with ``TypeError: *-unpack
in call sites is not yet supported`` (#3257, #3269):

  * a comprehension's iterable or condition, ``[x for x in *y]``, and a dict
    key, ``{*a: 1}``, are invalid syntax at the star (at the colon after a
    first element: CPython read a set display until then);
  * so are a keyword argument's value and a parameter's default, ``f(x=*b)``
    and ``def f(a=*b)``, and the operand of ``not``, ``await``, ``raise``,
    ``assert``, ``lambda``, a decorator, a conditional's test, an ``or``;
  * a LONE starred for iterable or yield value is CPython's code generator's
    ``can't use starred expression here``, as a lone starred assignment
    value already was: ``for x in *y:``, ``yield *a``.

A star where the grammar has one still compiles, and a ``*args`` annotation
is still PEP 646's star_expression: ``def f(*args: *Ts)``.  ``with a as *b``
reads a star target again, so its error is the starred-target one, and a
with item's context manager, CPython's ``expression``, has no star:
``with *a:`` is invalid syntax at the star (#3236), and so is
``with (a as b, *c):``, where the parenthesized items get further than
reading the parentheses as an expression (#3242's rule).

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
    # A comprehension's iterable or condition (#3257).
    'a list comprehension iterable': '[x for x in *y]\n',
    'a set comprehension iterable': '{x for x in *y}\n',
    'a dict comprehension iterable': '{x: 1 for x in *y}\n',
    'a generator expression iterable': '(x for x in *y)\n',
    'a generator argument iterable': 'f(x for x in *y)\n',
    'an async comprehension iterable': '[x async for x in *y]\n',
    'a second for clause iterable': '[x for x in y for z in *w]\n',
    'a comprehension condition': '[x for x in y if *z]\n',
    'a second comprehension condition': '[x for x in y if a if *z]\n',
    'a condition before another': '[x for x in y if *z if a]\n',
    # A dict key (#3257).
    'a first dict key': '{*a: 1}\n',
    'a later dict key': '{3: 4, *a: 1}\n',
    'a first dict key before an unpacking': '{*a: 1, **b}\n',
    'a dict comprehension key': '{*a: 1 for x in a}\n',
    'a starred key and value': '{*a: *b}\n',
    'a starred element after a dict unpacking': '{**a, *b}\n',
    # A keyword argument's value or a parameter's default (#3269).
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
    # Other places no star stands.
    'a not operand': 'not *a\n',
    'an if condition': 'if *a: pass\n',
    'a while condition': 'while *a: pass\n',
    'an assert test': 'assert *a\n',
    'an assert message': 'assert x, *a\n',
    'a conditional test': 'x if *a else y\n',
    'a lambda body': 'lambda: *a\n',
    'a starred lambda parameter body': 'lambda *a: *a\n',
    'an await operand': 'async def f():\n    await *a\n',
    'a yield from operand': 'def f():\n    yield from *a\n',
    'a raise operand': 'raise *a\n',
    'an or operand': 'a or *b\n',
    'a walrus value': '(x := *a)\n',
    'a decorator': '@*a\ndef f(): pass\n',
    'an except star type': 'try:\n    pass\nexcept* *a:\n    pass\n',
    'a type alias value': 'type T = *a\n',
    'a global name': 'global *a\n',
    'an import alias': 'import a as *b\n',
    'an or after a starred for iterable': 'for x in *b or c: pass\n',
    'a conditional after a starred for iterable': 'for x in *b if c else d: pass\n',
    'a conditional after a starred display element': 'x = [*a if b else c]\n',
    # A lone starred for iterable or yield value.
    'a for iterable': 'for x in *y: pass\n',
    'an async for iterable': 'async def f():\n    async for x in *b: pass\n',
    'a for iterable before a starred target': 'for *a in *b: pass\n',
    'a for iterable before a break outside a loop': 'for x in *b:\n    break\nbreak\n',
    'a for iterable before a return outside a function': 'for x in *b: pass\nreturn 1\n',
    'a starred assignment before a for iterable': 'x = *c\nfor x in *b: pass\n',
    'a yield value': 'def f():\n    yield *a\n',
    'an assigned yield value': 'def f():\n    x = yield *a\n',
    'a yield value before a starred return': 'def f():\n    yield *a\n    return *b\n',
    'a yield value in a lambda': 'def f():\n    lambda: (yield *a)\n',
    'a yield value outside a function': 'yield *a\n',
    'a yield value in a class body': 'class C:\n    yield *a\n',
    'a yield value in a comprehension': 'def f():\n    [(yield *a) for x in y]\n',
    # A with item's target is a star target.
    'a with target': 'with a as *b: pass\n',
    'a with target before another item': 'with a as *b, c: pass\n',
    'a parenthesized with target': 'with (a as *b): pass\n',
    'a parenthesized with target before another item': 'with (a as *b, c as d): pass\n',
    # A with item's context manager is an expression, which has no star (#3236).
    'a with context manager': 'with *a: pass\n',
    'a with context manager before an as': 'with *a as b: pass\n',
    'a second with context manager': 'with a, *b: pass\n',
    'a parenthesized with context manager': 'with (*a): pass\n',
    'a parenthesized with context manager before an as': 'with (*a) as b: pass\n',
    'an async with context manager': 'async def f():\n    async with *a: pass\n',
    'a star after a parenthesized with item': 'with (a as b, *c): pass\n',
    'a star after a parenthesized with item before an as': 'with (a as b, *c) as d: pass\n',
    'a star before a parenthesized with item': 'with (*a, b as c): pass\n',
    'a starred with target before a name': 'with a as *b c: pass\n',
    'a parenthesized starred with target before a name': 'with (a as *b c): pass\n',
    'a starred with target before a not': 'with a as *b not: pass\n',
    'a parenthesized starred with target before a star': 'with (a as *b, *c): pass\n',
    'a starred attribute with target': 'with a as *b.c: pass\n',
    'a starred subscript with target': 'with a as *b[0]: pass\n',
    'a starred conditional with target': 'with a as *b if c else d: pass\n',
    'a starred walrus with target': 'with (a as *b := c): pass\n',
    'a starred lambda with target': 'with a as *lambda: 1: pass\n',
    'a starred with target missing a comma': 'with a as *(b c): pass\n',
    "a star before a second with item's as": 'with a as b, *c as d: pass\n',
    # A *args annotation is a star_expression.
    'a starred *args annotation': 'def f(*args: *Ts): pass\n',
    'a starred *args annotation with an operator': 'def f(*args: *Ts | int): pass\n',
    'a starred conditional *args annotation': 'def f(*args: *a if b else c): pass\n',
    'a double-starred *args annotation': 'def f(*args: **a): pass\n',
    'a starred parameter annotation': 'def f(a: *b): pass\n',
    # A star where the grammar has one.
    'a starred tuple as a for iterable': 'for x in *y, z: pass\n',
    'a parenthesized tuple as a comprehension iterable': '[x for x in (*y,)]\n',
    'a set display': '{*a, *b}\n',
    'a list display': '[*a, *b]\n',
    'a dict unpacking': '{**a, 3: 4}\n',
    'a starred subscript': 'a[*b]\n',
    'a starred conditional subscript': 'a[*b if c else d]\n',
    'a starred argument': 'print(*a)\n',
    'a starred conditional argument': 'print(*a if b else c)\n',
    'a starred or argument': 'f(*a or b)\n',
    'a starred class base': 'class C(*a): pass\n',
    'a starred tuple value': 'x = *a, b\n',
    'a starred tuple return': 'def f():\n    return *a, b\n',
    'a starred tuple yield': 'def f():\n    yield *a, b\n',
    'a starred tuple in a comprehension condition': '[x for x in y if (*z,)]\n',
    'a starred target': '*a, b = c\n',
    'a starred for target': 'for *a, b in c: pass\n',
    'a starred with target in a tuple': 'with a as (*b, c): pass\n',
    'a starred with target in a list': 'with a as [*b]: pass\n',
    'a parenthesized tuple as a with context manager': 'with (a, *b): pass\n',
    'parenthesized starred with targets in a tuple and a list': 'with (a as (*b, c), d as [*e]): pass\n',
    'a parenthesized tuple with context manager before an as': 'with (a, *b) as c: pass\n',
    'a starred match subject': 'match *a, b:\n    case 1: pass\n',
    'an f-string starred tuple': 'f"{*a,}"\n',
    'an except star': 'try:\n    pass\nexcept *a:\n    pass\n',
    'a multiplication by a name called exec': 'exec *a\n',
    'a parenthesized tuple as a keyword value': 'f(x=(*b,))\n',
    'a parenthesized tuple as a default': 'def f(a=(*b,)): pass\n',
    'a list display as a default': 'lambda a=[*b]: 0\n',
    'a starred argument after a keyword': 'f(x=1, *b)\n',
    'a double-starred argument': 'f(x=1, **b)\n',
    'a starred parameter before a default': 'def f(*a, b=1): pass\n',
    'a lambda starred parameter before a default': 'lambda *a, b=1: 0\n',
}

RESULTS = {k: outcome(v) for k, v in SOURCES.items()}


def starred_annotation():
    ns = {}
    exec('def f(*args: *tuple[int, ...]): return args\n', ns)
    return ns['f'](1, 2), repr(ns['f'].__annotations__['args'])


def with_starred_targets():
    import contextlib
    with contextlib.nullcontext((1, 2, 3)) as (first, *rest):
        pass
    return first, rest


def starred_iterable():
    y = [1, 2]
    return [x for x in (*y, 3)], [x for x in range(3) if (*y,)]


RESULTS['running a starred *args annotation'] = starred_annotation()
RESULTS['running a starred with target'] = with_starred_targets()
RESULTS['running a starred iterable'] = starred_iterable()


EXPECTED = {
    'a list comprehension iterable': ('invalid syntax', 1, 13, 1, 14),
    'a set comprehension iterable': ('invalid syntax', 1, 13, 1, 14),
    'a dict comprehension iterable': ('invalid syntax', 1, 16, 1, 17),
    'a generator expression iterable': ('invalid syntax', 1, 13, 1, 14),
    'a generator argument iterable': ('invalid syntax', 1, 14, 1, 15),
    'an async comprehension iterable': ('invalid syntax', 1, 19, 1, 20),
    'a second for clause iterable': ('invalid syntax', 1, 24, 1, 25),
    'a comprehension condition': ('invalid syntax', 1, 18, 1, 19),
    'a second comprehension condition': ('invalid syntax', 1, 23, 1, 24),
    'a condition before another': ('invalid syntax', 1, 18, 1, 19),
    'a first dict key': ('invalid syntax', 1, 4, 1, 5),
    'a later dict key': ('invalid syntax', 1, 8, 1, 9),
    'a first dict key before an unpacking': ('invalid syntax', 1, 4, 1, 5),
    'a dict comprehension key': ('invalid syntax', 1, 4, 1, 5),
    'a starred key and value': ('invalid syntax', 1, 4, 1, 5),
    'a starred element after a dict unpacking': ('invalid syntax', 1, 7, 1, 8),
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
    'a not operand': ('invalid syntax', 1, 5, 1, 6),
    'an if condition': ('invalid syntax', 1, 4, 1, 5),
    'a while condition': ('invalid syntax', 1, 7, 1, 8),
    'an assert test': ('invalid syntax', 1, 8, 1, 9),
    'an assert message': ('invalid syntax', 1, 11, 1, 12),
    'a conditional test': ('invalid syntax', 1, 6, 1, 7),
    'a lambda body': ('invalid syntax', 1, 9, 1, 10),
    'a starred lambda parameter body': ('invalid syntax', 1, 12, 1, 13),
    'an await operand': ('invalid syntax', 2, 11, 2, 12),
    'a yield from operand': ('invalid syntax', 2, 16, 2, 17),
    'a raise operand': ('invalid syntax', 1, 7, 1, 8),
    'an or operand': ('invalid syntax', 1, 6, 1, 7),
    'a walrus value': ('invalid syntax', 1, 7, 1, 8),
    'a decorator': ('invalid syntax', 1, 2, 1, 3),
    'an except star type': ('invalid syntax', 3, 9, 3, 10),
    'a type alias value': ('invalid syntax', 1, 10, 1, 11),
    'a global name': ('invalid syntax', 1, 8, 1, 9),
    'an import alias': ('invalid syntax', 1, 13, 1, 14),
    'an or after a starred for iterable': ('invalid syntax', 1, 13, 1, 15),
    'a conditional after a starred for iterable': ('invalid syntax', 1, 13, 1, 15),
    'a conditional after a starred display element': ('invalid syntax', 1, 9, 1, 11),
    'a for iterable': ("can't use starred expression here", 1, 10, 1, 12),
    'an async for iterable': ("can't use starred expression here", 2, 20, 2, 22),
    'a for iterable before a starred target': ("can't use starred expression here", 1, 11, 1, 13),
    'a for iterable before a break outside a loop': ("can't use starred expression here", 1, 10, 1, 12),
    'a for iterable before a return outside a function': ("can't use starred expression here", 1, 10, 1, 12),
    'a starred assignment before a for iterable': ("can't use starred expression here", 1, 5, 1, 7),
    'a yield value': ("can't use starred expression here", 2, 11, 2, 13),
    'an assigned yield value': ("can't use starred expression here", 2, 15, 2, 17),
    'a yield value before a starred return': ("can't use starred expression here", 2, 11, 2, 13),
    'a yield value in a lambda': ("can't use starred expression here", 2, 20, 2, 22),
    'a yield value outside a function': ("'yield' outside function", 1, 1, 1, 9),
    'a yield value in a class body': ("'yield' outside function", 2, 5, 2, 13),
    'a yield value in a comprehension': ("'yield' inside list comprehension", 2, 7, 2, 15),
    'a with target': ('starred assignment target must be in a list or tuple', 1, 11, 1, 13),
    'a with target before another item': ('starred assignment target must be in a list or tuple', 1, 11, 1, 13),
    'a parenthesized with target': ('starred assignment target must be in a list or tuple', 1, 12, 1, 14),
    'a parenthesized with target before another item': ('starred assignment target must be in a list or tuple', 1, 12, 1, 14),
    'a with context manager': ('invalid syntax', 1, 6, 1, 7),
    'a with context manager before an as': ('invalid syntax', 1, 6, 1, 7),
    'a second with context manager': ('invalid syntax', 1, 9, 1, 10),
    'a parenthesized with context manager': ('cannot use starred expression here', 1, 7, 1, 9),
    'a parenthesized with context manager before an as': ('cannot use starred expression here', 1, 7, 1, 9),
    'an async with context manager': ('invalid syntax', 2, 16, 2, 17),
    'a star after a parenthesized with item': ('invalid syntax', 1, 15, 1, 16),
    'a star after a parenthesized with item before an as': ('invalid syntax', 1, 15, 1, 16),
    'a star before a parenthesized with item': ('invalid syntax', 1, 13, 1, 15),
    'a starred with target before a name': ('invalid syntax', 1, 14, 1, 15),
    'a parenthesized starred with target before a name': ('invalid syntax', 1, 15, 1, 16),
    'a starred with target before a not': ('invalid syntax', 1, 14, 1, 17),
    'a parenthesized starred with target before a star': ('invalid syntax', 1, 16, 1, 17),
    'a starred attribute with target': ('starred assignment target must be in a list or tuple', 1, 11, 1, 15),
    'a starred subscript with target': ('starred assignment target must be in a list or tuple', 1, 11, 1, 16),
    'a starred conditional with target': ('invalid syntax', 1, 14, 1, 16),
    'a starred walrus with target': ('invalid syntax', 1, 15, 1, 17),
    'a starred lambda with target': ('invalid syntax', 1, 12, 1, 18),
    'a starred with target missing a comma': ('invalid syntax. Perhaps you forgot a comma?', 1, 13, 1, 16),
    "a star before a second with item's as": ('invalid syntax', 1, 14, 1, 15),
    'a starred *args annotation': 'compiled',
    'a starred *args annotation with an operator': 'compiled',
    'a starred conditional *args annotation': ('invalid syntax', 1, 17, 1, 19),
    'a double-starred *args annotation': ('invalid syntax', 1, 14, 1, 16),
    'a starred parameter annotation': ('invalid syntax', 1, 10, 1, 11),
    'a starred tuple as a for iterable': 'compiled',
    'a parenthesized tuple as a comprehension iterable': 'compiled',
    'a set display': 'compiled',
    'a list display': 'compiled',
    'a dict unpacking': 'compiled',
    'a starred subscript': 'compiled',
    'a starred conditional subscript': 'compiled',
    'a starred argument': 'compiled',
    'a starred conditional argument': 'compiled',
    'a starred or argument': 'compiled',
    'a starred class base': 'compiled',
    'a starred tuple value': 'compiled',
    'a starred tuple return': 'compiled',
    'a starred tuple yield': 'compiled',
    'a starred tuple in a comprehension condition': 'compiled',
    'a starred target': 'compiled',
    'a starred for target': 'compiled',
    'a starred with target in a tuple': 'compiled',
    'a starred with target in a list': 'compiled',
    'a parenthesized tuple as a with context manager': 'compiled',
    'parenthesized starred with targets in a tuple and a list': 'compiled',
    'a parenthesized tuple with context manager before an as': 'compiled',
    'a starred match subject': 'compiled',
    'an f-string starred tuple': 'compiled',
    'an except star': 'compiled',
    'a multiplication by a name called exec': 'compiled',
    'a parenthesized tuple as a keyword value': 'compiled',
    'a parenthesized tuple as a default': 'compiled',
    'a list display as a default': 'compiled',
    'a starred argument after a keyword': 'compiled',
    'a double-starred argument': 'compiled',
    'a starred parameter before a default': 'compiled',
    'a lambda starred parameter before a default': 'compiled',
    'running a starred *args annotation': ((1, 2), '*tuple[int, ...]'),
    'running a starred with target': (1, [2, 3]),
    'running a starred iterable': ([1, 2, 3], [0, 1, 2]),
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
