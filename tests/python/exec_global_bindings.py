"""In code exec() runs, every way to bind a name obeys its ``global`` declaration (#3798).

Only a plain assignment and ``del`` did.  A ``for``, ``with``, ``def``, ``class``,
``import``, ``except`` or ``match`` in a nested function bound the enclosing function's
local of the same name instead of the global.
"""
import sys

r = {}
BINDINGS = {
    'assignment': 'h = 1',
    'augmented': 'h = 1\nh += 1',
    'walrus': '(h := 4)',
    'walrus in a comprehension': '[(h := q) for q in (1, 2)]',
    'unpacked': 'h, *k = 1, 2, 3',
    'starred': 'k, *h = 1, 2',
    'chained': 'k = h = 6',
    'for': 'for h in 1, 2: pass',
    'for, unpacked': 'for h, k in [(1, 2)]: pass',
    'with': 'with Manager() as h: pass',
    'with, unpacked': 'with Manager() as (h, k): pass',
    'def': 'def h(): return 1',
    'def in an if': 'if 1:\n    def h(a=[]): return a',
    'decorated def': '@deco\ndef h(): return 1',
    'twice decorated def': '@deco\n@deco\ndef h(a=3): return 1',
    'async def': 'async def h(): pass',
    'class': 'class h: x = 1',
    'decorated class': '@deco\nclass h: x = 1',
    'import': 'import h',
    'import as': 'import sys as h',
    'from import': 'from sys import path as h',
    'except': 'try: 1/0\nexcept ZeroDivisionError as h: s = "h" in globals(), see()',
    'except, deleted there': 'try: 1/0\nexcept ZeroDivisionError as h: del h',
    'except, bound there': 'try: 1/0\nexcept ZeroDivisionError as h: h = 5',
    'except, left early': 'for q in 1, 2:\n    try: 1/0\n    except ZeroDivisionError as h: break',
    'except star': 'try: raise ExceptionGroup("a", [ValueError()])\nexcept* ValueError as h: s = see()',
    'match': 'match 5:\n    case h: pass',
    'match as': 'match 5:\n    case int() as h: pass',
    'match star': 'match [1, 2]:\n    case [_, *h]: pass',
    'match rest': 'match {1: 2}:\n    case {**h}: pass',
    'type': 'type h = int',
    'deleted': 'h = 1\ndel h',
    'def deleted': 'def h(): pass\ndel h',
}
PRELUDE = """
class Manager:
    def __enter__(self): return 3, 4
    def __exit__(self, *a): pass
def deco(f):
    f.decorated = getattr(f, 'decorated', 0) + 1
    return f
def see():
    try: return type(h).__name__, getattr(h, 'decorated', 0)
    except NameError: return 'unbound'
"""
SHAPES = {
    'function': "def f():\n    global h\n    s = None\n{4}\n    return s, see()\nseen = f()\n",
    'nested': "def o():\n    h = 'outer'\n    def f():\n        global h\n        s = None\n{8}\n"
              "        return s, see()\n    return f(), h\nseen = o()\n",
    'method': "class C:\n    def f(self):\n        global h\n        s = None\n{8}\n        return s, see()\nseen = C().f()\n",
    'class body': "class C:\n    global h\n    s = None\n{4}\nseen = C.s, see(), 'h' in vars(C)\n",
}


def ran(src, *spaces):
    try:
        exec(src, *spaces)
    except Exception as e:
        return type(e).__name__, str(e)
    return ['h' in d for d in spaces] + [spaces[-1]['seen']]


def fill(shape, binding):
    for n in 4, 8:
        shape = shape.replace('{%d}' % n, '\n'.join(' ' * n + line for line in binding.split('\n')))
    return PRELUDE + shape


sys.modules['h'] = sys
for label, binding in BINDINGS.items():
    r[label] = [ran(fill(shape, binding), {}) for shape in SHAPES.values()]
del sys.modules['h']

# With a locals mapping of its own, the global still goes to the globals.
r['two spaces'] = [
    ran('global see, deco, Manager\n' + fill(SHAPES['function'], BINDINGS[label]), {}, {})
    for label in ('for', 'with', 'def', 'class', 'from import', 'match', 'except')]


def names_of(src):
    g = {}
    exec(src, g)
    return {k: v for k, v in g.items() if k not in ('__builtins__', 'f')}


r['underscore'] = [
    names_of('def f():\n    global _\n    %s\nf()\n' % binding)
    for binding in ('_ = 1', '_ = 1; _ += 1', '(_ := 3)', 'for _ in 1, 2: pass', '_ = 1; del _',
                    'with open("/dev/null") as _: _ = 4')]
r['names smalltalk reserves'] = names_of(
    'def f():\n    global self, nil\n    for self in 1, 2: pass\n    with open("/dev/null") as nil: pass\n    nil = nil.closed\nf()\n')


def called_later():
    g = {}
    exec('def f(n):\n    global h\n    for h in range(n): pass\ndef see(): return h\n', g)
    seen = []
    g['f'](3)
    seen += [g['h'], g['see']()]
    g['h'] = 'mine'
    seen.append(g['see']())
    g['f'](5)
    return seen + [g['h'], g['see']()]


r['called after the exec'] = called_later()


EXPECTED = {
    'assignment': [[True, (None, ('int', 0))], [True, ((None, ('int', 0)), 'outer')], [True, (None, ('int', 0))], [True, (None, ('int', 0), False)]],
    'augmented': [[True, (None, ('int', 0))], [True, ((None, ('int', 0)), 'outer')], [True, (None, ('int', 0))], [True, (None, ('int', 0), False)]],
    'walrus': [[True, (None, ('int', 0))], [True, ((None, ('int', 0)), 'outer')], [True, (None, ('int', 0))], [True, (None, ('int', 0), False)]],
    'walrus in a comprehension': [[True, (None, ('int', 0))], [True, ((None, ('int', 0)), 'outer')], [True, (None, ('int', 0))], ('SyntaxError', 'assignment expression within a comprehension cannot be used in a class body (<string>, line 14)')],
    'unpacked': [[True, (None, ('int', 0))], [True, ((None, ('int', 0)), 'outer')], [True, (None, ('int', 0))], [True, (None, ('int', 0), False)]],
    'starred': [[True, (None, ('list', 0))], [True, ((None, ('list', 0)), 'outer')], [True, (None, ('list', 0))], [True, (None, ('list', 0), False)]],
    'chained': [[True, (None, ('int', 0))], [True, ((None, ('int', 0)), 'outer')], [True, (None, ('int', 0))], [True, (None, ('int', 0), False)]],
    'for': [[True, (None, ('int', 0))], [True, ((None, ('int', 0)), 'outer')], [True, (None, ('int', 0))], [True, (None, ('int', 0), False)]],
    'for, unpacked': [[True, (None, ('int', 0))], [True, ((None, ('int', 0)), 'outer')], [True, (None, ('int', 0))], [True, (None, ('int', 0), False)]],
    'with': [[True, (None, ('tuple', 0))], [True, ((None, ('tuple', 0)), 'outer')], [True, (None, ('tuple', 0))], [True, (None, ('tuple', 0), False)]],
    'with, unpacked': [[True, (None, ('int', 0))], [True, ((None, ('int', 0)), 'outer')], [True, (None, ('int', 0))], [True, (None, ('int', 0), False)]],
    'def': [[True, (None, ('function', 0))], [True, ((None, ('function', 0)), 'outer')], [True, (None, ('function', 0))], [True, (None, ('function', 0), False)]],
    'def in an if': [[True, (None, ('function', 0))], [True, ((None, ('function', 0)), 'outer')], [True, (None, ('function', 0))], [True, (None, ('function', 0), False)]],
    'decorated def': [[True, (None, ('function', 1))], [True, ((None, ('function', 1)), 'outer')], [True, (None, ('function', 1))], [True, (None, ('function', 1), False)]],
    'twice decorated def': [[True, (None, ('function', 2))], [True, ((None, ('function', 2)), 'outer')], [True, (None, ('function', 2))], [True, (None, ('function', 2), False)]],
    'async def': [[True, (None, ('function', 0))], [True, ((None, ('function', 0)), 'outer')], [True, (None, ('function', 0))], [True, (None, ('function', 0), False)]],
    'class': [[True, (None, ('type', 0))], [True, ((None, ('type', 0)), 'outer')], [True, (None, ('type', 0))], [True, (None, ('type', 0), False)]],
    'decorated class': [[True, (None, ('type', 1))], [True, ((None, ('type', 1)), 'outer')], [True, (None, ('type', 1))], [True, (None, ('type', 1), False)]],
    'import': [[True, (None, ('module', 0))], [True, ((None, ('module', 0)), 'outer')], [True, (None, ('module', 0))], [True, (None, ('module', 0), False)]],
    'import as': [[True, (None, ('module', 0))], [True, ((None, ('module', 0)), 'outer')], [True, (None, ('module', 0))], [True, (None, ('module', 0), False)]],
    'from import': [[True, (None, ('list', 0))], [True, ((None, ('list', 0)), 'outer')], [True, (None, ('list', 0))], [True, (None, ('list', 0), False)]],
    'except': [[False, ((True, ('ZeroDivisionError', 0)), 'unbound')], [False, (((True, ('ZeroDivisionError', 0)), 'unbound'), 'outer')], [False, ((True, ('ZeroDivisionError', 0)), 'unbound')], [False, ((True, ('ZeroDivisionError', 0)), 'unbound', False)]],
    'except, deleted there': [[False, (None, 'unbound')], [False, ((None, 'unbound'), 'outer')], [False, (None, 'unbound')], [False, (None, 'unbound', False)]],
    'except, bound there': [[False, (None, 'unbound')], [False, ((None, 'unbound'), 'outer')], [False, (None, 'unbound')], [False, (None, 'unbound', False)]],
    'except, left early': [[False, (None, 'unbound')], [False, ((None, 'unbound'), 'outer')], [False, (None, 'unbound')], [False, (None, 'unbound', False)]],
    'except star': [[False, (('ExceptionGroup', 0), 'unbound')], [False, ((('ExceptionGroup', 0), 'unbound'), 'outer')], [False, (('ExceptionGroup', 0), 'unbound')], [False, (('ExceptionGroup', 0), 'unbound', False)]],
    'match': [[True, (None, ('int', 0))], [True, ((None, ('int', 0)), 'outer')], [True, (None, ('int', 0))], [True, (None, ('int', 0), False)]],
    'match as': [[True, (None, ('int', 0))], [True, ((None, ('int', 0)), 'outer')], [True, (None, ('int', 0))], [True, (None, ('int', 0), False)]],
    'match star': [[True, (None, ('list', 0))], [True, ((None, ('list', 0)), 'outer')], [True, (None, ('list', 0))], [True, (None, ('list', 0), False)]],
    'match rest': [[True, (None, ('dict', 0))], [True, ((None, ('dict', 0)), 'outer')], [True, (None, ('dict', 0))], [True, (None, ('dict', 0), False)]],
    'type': [[True, (None, ('TypeAliasType', 0))], [True, ((None, ('TypeAliasType', 0)), 'outer')], [True, (None, ('TypeAliasType', 0))], [True, (None, ('TypeAliasType', 0), False)]],
    'deleted': [[False, (None, 'unbound')], [False, ((None, 'unbound'), 'outer')], [False, (None, 'unbound')], [False, (None, 'unbound', False)]],
    'def deleted': [[False, (None, 'unbound')], [False, ((None, 'unbound'), 'outer')], [False, (None, 'unbound')], [False, (None, 'unbound', False)]],
    'two spaces': [[True, False, (None, ('int', 0))], [True, False, (None, ('tuple', 0))], [True, False, (None, ('function', 0))], [True, False, (None, ('type', 0))], [True, False, (None, ('list', 0))], [True, False, (None, ('int', 0))], [False, False, ((True, ('ZeroDivisionError', 0)), 'unbound')]],
    'underscore': [{'_': 1}, {'_': 2}, {'_': 3}, {'_': 2}, {}, {'_': 4}],
    'names smalltalk reserves': {'self': 2, 'nil': True},
    'called after the exec': [2, 2, 'mine', 4, 4],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
