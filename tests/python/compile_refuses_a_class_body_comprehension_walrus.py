"""Fixture: ``compile()`` refuses a walrus in a comprehension whose enclosing
scope is a class body (#2356).

PEP 572: a walrus in a comprehension binds in the scope around the
comprehension, and when that scope is a class body there is nowhere for it to
go, so CPython's symbol table refuses the program with ``assignment expression
within a comprehension cannot be used in a class body``.  Grail raised that
only from code generation, which ``compile()`` never reaches for a class body:
``compile()`` answered a code object and only ``exec()`` of it raised.  The
check now runs in the parser's validation pass, so ``compile()``, ``exec()``
and import all raise it, at CPython's line and column.

Every expectation is CPython 3.14's, verified by running this file directly.
Each check answers ``(msg, lineno, offset)`` for a SyntaxError, or ``'ok'``.

* ``issue_2356``: the issue's repro, through ``compile()`` and ``exec()``.
* ``triage``: in a class inside a def, and in a class-body lambda's default.
* ``forms``: every comprehension form, a nested comprehension, a walrus in an
  ``if`` clause, in a lambda's default inside the comprehension, and a
  comprehension in a def's default.
* ``positions``: the class-body positions that are the class's scope too:
  annotations, a nested class's bases, keywords and decorator, an f-string, a
  match guard, a ``for`` iterable, a ``with`` item, a conditional expression,
  a generic class's body, and the body after a nested class.
* ``legal``: what is not refused -- a lambda's body, a method's body, an async
  method's, a module-level class's bases and a module-level comprehension.
* ``order``: which error CPython reports when there are two.  The
  comprehension's own rules come first (an iteration-variable rebind, an
  iterable walrus, an inner comprehension's rebind), the class-body refusal
  before a later comprehension's rebind, and before a ``return``, ``yield`` or
  ``nonlocal`` on a later or an EARLIER line, which CPython reports after its
  symbol table.
* ``type_alias``: a class-body ``type`` statement is a scope of its own, with
  its own message.
"""


def compiled(src):
    try:
        compile(src, '<s>', 'exec')
    except SyntaxError as e:
        return (e.msg, e.lineno, e.offset)
    return 'ok'


def executed(src):
    try:
        exec(src, {'x': [], 'y': [], 's': [], 'z': [], 'dec': lambda f: f})
    except SyntaxError as e:
        return (e.msg, e.lineno, e.offset)
    return 'ok'


MSG = 'assignment expression within a comprehension cannot be used in a class body'

r = {}

issue = 'class C:\n    [(j := i) for i in range(5)]\n'
r['issue_2356'] = (compiled(issue), executed(issue))

r['triage'] = [compiled(src) for src in (
    'def f():\n    class C:\n        [(j := i) for i in range(5)]\n',
    'class C:\n    f = lambda a=[(j := i) for i in range(2)]: a\n',
    'class C:\n    def f(a=[(j := i) for i in range(2)]): pass\n',
)]

r['forms'] = [compiled(src) for src in (
    'class C:\n    {(j := i): 1 for i in range(2)}\n',
    'class C:\n    {(j := i) for i in range(2)}\n',
    'class C:\n    ((j := i) for i in range(2))\n',
    'class C:\n    [[(j := i) for i in x] for x in y]\n',
    'class C:\n    [x for x in range(3) if (j := x)]\n',
    'class C:\n    [lambda v=(w := x): v for x in s]\n',
    'class C:\n    [lambda v=lambda u=(w := x): u: v for x in s]\n',
)]

r['positions'] = [compiled(src) for src in (
    'class C:\n    def f(a: [(j := i) for i in x]): pass\n',
    'class C:\n    def f(a) -> [(j := i) for i in x]: pass\n',
    'class C:\n    x: [(j := i) for i in y]\n',
    'class C:\n    x: int = [(j := i) for i in y]\n',
    'class C:\n    class D([(j := i) for i in y][0]): pass\n',
    'class C:\n    class D(metaclass=[(j := i) for i in y][0]): pass\n',
    'class C:\n    @[(j := i) for i in y][0]\n    class D: pass\n',
    'class C:\n    @dec([(j := i) for i in range(2)])\n    def f(self): pass\n',
    'class C:\n    f"{[(j := i) for i in y]}"\n',
    'class C:\n    match x:\n        case 1 if [(j := i) for i in y]: pass\n',
    'class C:\n    for z in [(j := i) for i in y]: pass\n',
    'class C:\n    with [(j := i) for i in y] as z: pass\n',
    'class C:\n    x = [(j := i) for i in y] if 1 else 2\n',
    'class C[T]:\n    [(j := i) for i in range(5)]\n',
    'class C:\n    class D:\n        pass\n    [(j := i) for i in range(5)]\n',
)]

r['legal'] = [compiled(src) for src in (
    'class C:\n    [lambda: (w := x) for x in s]\n',
    'class C:\n    lambda: [(j := i) for i in y]\n',
    'class C:\n    def f(self):\n        return [(j := i) for i in range(2)]\n',
    'class C:\n    async def f(): return [(j := i) async for i in y]\n',
    'class C(*[(j := i) for i in range(2)]):\n    pass\n',
    '[(j := i) for i in range(5)]\n',
    'def f():\n    return [(j := i) for i in range(5)]\n',
)]

r['order'] = [compiled(src) for src in (
    'class C:\n    [(i := 1) for i in range(5)]\n',
    'class C:\n    [(j := 1) for i in range(5) for j in range(2)]\n',
    'class C:\n    [i for i in (j := [1])]\n',
    'class C:\n    [x for x in [(j := 1) for _ in y]]\n',
    'class C:\n    [[(i := 1) for i in range(5)] for x in y]\n',
    'class C:\n    [(j := 1) for i in range(5)]\n    [(k := 1) for k in range(5)]\n',
    'class C:\n    [(k := 1) for k in range(5)]\n    [(j := 1) for i in range(5)]\n',
    'class C:\n    [(j := i) for i in range(5)]\n    return 1\n',
    'class C:\n    [(j := i) for i in range(5)]\n    yield 1\n',
    'class C:\n    [(j := i) for i in range(5)]\n    nonlocal q\n',
    'class C:\n    return 1\n    [(j := i) for i in range(5)]\n',
    'class C:\n    yield 1\n    [(j := i) for i in range(5)]\n',
)]

r['type_alias'] = compiled('class C:\n    type X = [(j := i) for i in y]\n')


REBIND = "assignment expression cannot rebind comprehension iteration variable '%s'"
ITERABLE = 'assignment expression cannot be used in a comprehension iterable expression'

EXPECTED = {
    'issue_2356': ((MSG, 2, 7), (MSG, 2, 7)),
    'triage': [(MSG, 3, 11), (MSG, 2, 20), (MSG, 2, 15)],
    'forms': [(MSG, 2, 7), (MSG, 2, 7), (MSG, 2, 7), (MSG, 2, 8), (MSG, 2, 30),
              (MSG, 2, 16), (MSG, 2, 25)],
    'positions': [(MSG, 2, 16), (MSG, 2, 19), (MSG, 2, 10), (MSG, 2, 16),
                  (MSG, 2, 15), (MSG, 2, 25), (MSG, 2, 8), (MSG, 2, 12),
                  (MSG, 2, 10), (MSG, 3, 21), (MSG, 2, 16), (MSG, 2, 12),
                  (MSG, 2, 11), (MSG, 2, 7), (MSG, 4, 7)],
    'legal': ['ok', 'ok', 'ok', 'ok', 'ok', 'ok', 'ok'],
    'order': [(REBIND % 'i', 2, 7), (REBIND % 'j', 2, 7), (ITERABLE, 2, 18),
              (ITERABLE, 2, 19), (REBIND % 'i', 2, 8), (MSG, 2, 7),
              (REBIND % 'k', 2, 7), (MSG, 2, 7), (MSG, 2, 7), (MSG, 2, 7),
              (MSG, 3, 7), (MSG, 3, 7)],
    'type_alias': ('assignment expression within a comprehension cannot be used '
                   'in a type alias', 2, 16),
}

KEYS = sorted(EXPECTED)


if __name__ == '__main__':
    for key in KEYS:
        print('%-5s %-12s -> %r' % ('OK' if r[key] == EXPECTED[key] else 'FAIL', key, r[key]))
