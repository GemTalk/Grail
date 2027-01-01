"""A name exec'd source declares ``global``, when the exec has separate locals (#3793).

exec(source, globals, locals) runs the source's top level with two namespaces.  A
name any scope of the source declares ``global`` is read from the globals and
stored there, at the top level too, whatever the locals hold under it.  EXPECTED is
CPython 3.14's answer: each entry is what happened, then the globals and the
locals that changed or are new.
"""

CASES = {
 'store globals() then read': "globals()['y'] = 5\nglobal y\nr = y",
 'given global read': "global k\nr = k",
 'given in both, read': "global b\nr = b",
 'assign then read': "global y\ny = 5\nr = y",
 'assign both': "global b\nb = 5\nr = b",
 'def': "global h\ndef h(): return 1\nr = h()",
 'class': "global h\nclass h: pass\nr = h.__name__",
 'import': "global sys\nimport sys\nr = sys.__name__",
 'from': "global path\nfrom os import path\nr = path.__name__[-4:]",
 'for': "global i\nfor i in 1, 2: pass\nr = i",
 'with': "import contextlib\nglobal w\nwith contextlib.nullcontext(3) as w: pass\nr = w",
 'except': "global e\ne = 1\ntry: 1/0\nexcept ZeroDivisionError as e: r = type(e).__name__",
 'unpack': "global p, q\np, q = 1, 2\nr = p, q",
 'aug': "global k\nk += 1\nr = k",
 'del': "global k\ndel k\nr = 'k' in globals()",
 'del missing': "global zz\ndel zz",
 'match': "global m\nmatch 3:\n  case m: pass\nr = m",
 'walrus': "global wa\n(wa := 4)\nr = wa",
 'walrus comp': "global wa\nr = [wa := x for x in (1, 2)], wa",
 'nested def reads': "global n\nn = 1\ndef f(): return n\nr = f()",
 'nested def after store': "global n\ndef f(): return n\nglobals()['n'] = 7\nr = f()",
 'comp reads': "global k\nr = [k for _ in 'a']",
 'lambda reads': "global k\nr = (lambda: k)()",
 'class body reads': "global k\nclass C: x = k\nr = C.x",
 'builtin': "global len\nr = len('ab')",
 'builtin bound': "global len\nlen = lambda x: 'mine'\nr = len('ab')",
 'annotated': "global_ = 1\nann: int = 3\nr = ann",
 'missing': "global zz\nr = zz",
 'in if': "if 1:\n    global t\n    t = 2\nr = t",
 'global in def then top': "def f():\n    global t\n    t = 9\nf()\nr = t",
 'call': "global k2\nr = k2(3)",
 'fn declares, both': "def f():\n    global b\n    return b\nr = f()",
 'fn declares, aug': "def f():\n    global b\n    b += '!'\n    return b\nr = f()",
 'aug both': "global b\nb += '!'\nr = b",
 'del both': "global b\ndel b\nr = 'b' in globals(), 'b' in locals()",
 'class declares, both': "class C:\n    global b\n    x = b\nr = C.x",
 'class binds, top declares': "global b\nclass C:\n    b = b\nr = C.b",
 'deep read': "global b\ndef f():\n    def g(): return b\n    return g()\nr = f()",
 'deep local': "global b\ndef f():\n    b = 1\n    def g(): return b\n    return g()\nr = f()",
 'param': "global b\ndef f(b): return b\nr = f(2)",
 'default': "global b\ndef f(x=b): return x\nr = f()",
 'comp target': "global b\nr = [b for b in 'xy'], b",
 'gen': "global b\nr = list(b for _ in 'a')",
 'fn elsewhere declares': "def f():\n    global b\n    b = 5\nf()\nr = b",
 'sibling fn reads': "def f():\n    global b\n    b = 5\ndef g(): return b\nf()\nr = g()",
 'method': "global b\nclass C:\n    def m(self): return b\nr = C().m()",
 'declared by a fn not called': "def f():\n    global b\n    b = 5\ndef g(): return b\nr = g()",
 'declared by a fn, top read': "def f():\n    global b\n    b = 5\nr = b",
 'decorated': "d = lambda f: (lambda: ('d', f()))\nglobal b\n@d\ndef b(): return 1\nr = b()",
 'aug new': "global zz\nzz += 1",
 'aug in class': "class C:\n    global k\n    k += 1\nr = k",
 'fn declares, top stores': "def f():\n    global b\n    return b\nb = 7\nr = b, f()",
 'fn declares, top def': "def f():\n    global h\n    return h()\ndef h(): return 3\nr = f(), h()",
 'fn declares, top for': "def f():\n    global i\n    return i\nfor i in 1, 2: pass\nr = f(), i",
 'fn declares, top aug': "def f():\n    global k\nk += 1\nr = k",
 'fn declares, top del': "def f():\n    global b\ndel b\nr = 'b' in globals(), 'b' in locals()",
 'class declares, top stores': "class C:\n    global b\nb = 7\nr = b",
 'fn declares, other local': "def f():\n    global b\ndef g():\n    b = 2\n    return b\nr = g(), b",
 'fn declares, except': "def f():\n    global e\ntry: 1/0\nexcept ZeroDivisionError as e: r = type(e).__name__, 'e' in globals(), 'e' in locals()",
 'attr of': "global b\nr = b.upper()",
 'call of deleted': "global k2\ndel k2\nr = k2(1)",
 'builtin in locals': "global max\nr = max(1, 2)",
 'str': "global k\nr = f'{k}'",
}


class Live(dict):
    """Locals exec() reads through __getitem__ as the source runs."""

    def __getitem__(self, key):
        return 'from Live' if key == 'b' else dict.__getitem__(self, key)


def shown(new, old):
    """What ``new`` gained, changed and lost against ``old``."""
    def show(v):
        return v if isinstance(v, (int, str, tuple, list)) else type(v).__name__
    out = {k: show(new[k]) for k in sorted(new) if k not in old or new[k] is not old[k]}
    out.pop('__builtins__', None)
    out.pop('__annotate__', None)
    out.pop('__conditional_annotations__', None)
    return out, sorted(set(old) - set(new))


def ran(source, locals_):
    g = {'k': 1, 'b': 'gb', 'k2': lambda x: x * 2}
    old_g, old_l = dict(g), dict(locals_)
    try:
        exec(source, g, locals_)
        what = 'ran'
    except Exception as e:
        what = '%s: %s' % (type(e).__name__, e)
    return [what, *shown(g, old_g), *shown(dict(locals_.items()), old_l)]


r = {}
for _name, _source in CASES.items():
    r[_name] = ran(_source, {'b': 'lb', 'max': lambda *a: 'lmax'})
    r[_name + ', live locals'] = ran(_source, Live())


EXPECTED = {
    'store globals() then read': ['ran', {'y': 5}, [], {'r': 5}, []],
    'store globals() then read, live locals': ['ran', {'y': 5}, [], {'r': 5}, []],
    'given global read': ['ran', {}, [], {'r': 1}, []],
    'given global read, live locals': ['ran', {}, [], {'r': 1}, []],
    'given in both, read': ['ran', {}, [], {'r': 'gb'}, []],
    'given in both, read, live locals': ['ran', {}, [], {'r': 'gb'}, []],
    'assign then read': ['ran', {'y': 5}, [], {'r': 5}, []],
    'assign then read, live locals': ['ran', {'y': 5}, [], {'r': 5}, []],
    'assign both': ['ran', {'b': 5}, [], {'r': 5}, []],
    'assign both, live locals': ['ran', {'b': 5}, [], {'r': 5}, []],
    'def': ['ran', {'h': 'function'}, [], {'r': 1}, []],
    'def, live locals': ['ran', {'h': 'function'}, [], {'r': 1}, []],
    'class': ['ran', {'h': 'type'}, [], {'r': 'h'}, []],
    'class, live locals': ['ran', {'h': 'type'}, [], {'r': 'h'}, []],
    'import': ['ran', {'sys': 'module'}, [], {'r': 'sys'}, []],
    'import, live locals': ['ran', {'sys': 'module'}, [], {'r': 'sys'}, []],
    'from': ['ran', {'path': 'module'}, [], {'r': 'path'}, []],
    'from, live locals': ['ran', {'path': 'module'}, [], {'r': 'path'}, []],
    'for': ['ran', {'i': 2}, [], {'r': 2}, []],
    'for, live locals': ['ran', {'i': 2}, [], {'r': 2}, []],
    'with': ['ran', {'w': 3}, [], {'contextlib': 'module', 'r': 3}, []],
    'with, live locals': ['ran', {'w': 3}, [], {'contextlib': 'module', 'r': 3}, []],
    'except': ['ran', {}, [], {'r': 'ZeroDivisionError'}, []],
    'except, live locals': ['ran', {}, [], {'r': 'ZeroDivisionError'}, []],
    'unpack': ['ran', {'p': 1, 'q': 2}, [], {'r': (1, 2)}, []],
    'unpack, live locals': ['ran', {'p': 1, 'q': 2}, [], {'r': (1, 2)}, []],
    'aug': ['ran', {'k': 2}, [], {'r': 2}, []],
    'aug, live locals': ['ran', {'k': 2}, [], {'r': 2}, []],
    'del': ['ran', {}, ['k'], {'r': False}, []],
    'del, live locals': ['ran', {}, ['k'], {'r': False}, []],
    'del missing': ["NameError: name 'zz' is not defined", {}, [], {}, []],
    'del missing, live locals': ["NameError: name 'zz' is not defined", {}, [], {}, []],
    'match': ['ran', {'m': 3}, [], {'r': 3}, []],
    'match, live locals': ['ran', {'m': 3}, [], {'r': 3}, []],
    'walrus': ['ran', {'wa': 4}, [], {'r': 4}, []],
    'walrus, live locals': ['ran', {'wa': 4}, [], {'r': 4}, []],
    'walrus comp': ['ran', {'wa': 2}, [], {'r': ([1, 2], 2)}, []],
    'walrus comp, live locals': ['ran', {'wa': 2}, [], {'r': ([1, 2], 2)}, []],
    'nested def reads': ['ran', {'n': 1}, [], {'f': 'function', 'r': 1}, []],
    'nested def reads, live locals': ['ran', {'n': 1}, [], {'f': 'function', 'r': 1}, []],
    'nested def after store': ['ran', {'n': 7}, [], {'f': 'function', 'r': 7}, []],
    'nested def after store, live locals': ['ran', {'n': 7}, [], {'f': 'function', 'r': 7}, []],
    'comp reads': ['ran', {}, [], {'r': [1]}, []],
    'comp reads, live locals': ['ran', {}, [], {'r': [1]}, []],
    'lambda reads': ['ran', {}, [], {'r': 1}, []],
    'lambda reads, live locals': ['ran', {}, [], {'r': 1}, []],
    'class body reads': ['ran', {}, [], {'C': 'type', 'r': 1}, []],
    'class body reads, live locals': ['ran', {}, [], {'C': 'type', 'r': 1}, []],
    'builtin': ['ran', {}, [], {'r': 2}, []],
    'builtin, live locals': ['ran', {}, [], {'r': 2}, []],
    'builtin bound': ['ran', {'len': 'function'}, [], {'r': 'mine'}, []],
    'builtin bound, live locals': ['ran', {'len': 'function'}, [], {'r': 'mine'}, []],
    'annotated': ['ran', {}, [], {'ann': 3, 'global_': 1, 'r': 3}, []],
    'annotated, live locals': ['ran', {}, [], {'ann': 3, 'global_': 1, 'r': 3}, []],
    'missing': ["NameError: name 'zz' is not defined", {}, [], {}, []],
    'missing, live locals': ["NameError: name 'zz' is not defined", {}, [], {}, []],
    'in if': ['ran', {'t': 2}, [], {'r': 2}, []],
    'in if, live locals': ['ran', {'t': 2}, [], {'r': 2}, []],
    'global in def then top': ['ran', {'t': 9}, [], {'f': 'function', 'r': 9}, []],
    'global in def then top, live locals': ['ran', {'t': 9}, [], {'f': 'function', 'r': 9}, []],
    'call': ['ran', {}, [], {'r': 6}, []],
    'call, live locals': ['ran', {}, [], {'r': 6}, []],
    'fn declares, both': ['ran', {}, [], {'f': 'function', 'r': 'gb'}, []],
    'fn declares, both, live locals': ['ran', {}, [], {'f': 'function', 'r': 'gb'}, []],
    'fn declares, aug': ['ran', {'b': 'gb!'}, [], {'f': 'function', 'r': 'gb!'}, []],
    'fn declares, aug, live locals': ['ran', {'b': 'gb!'}, [], {'f': 'function', 'r': 'gb!'}, []],
    'aug both': ['ran', {'b': 'gb!'}, [], {'r': 'gb!'}, []],
    'aug both, live locals': ['ran', {'b': 'gb!'}, [], {'r': 'gb!'}, []],
    'del both': ['ran', {}, ['b'], {'r': (False, True)}, []],
    'del both, live locals': ['ran', {}, ['b'], {'r': (False, False)}, []],
    'class declares, both': ['ran', {}, [], {'C': 'type', 'r': 'gb'}, []],
    'class declares, both, live locals': ['ran', {}, [], {'C': 'type', 'r': 'gb'}, []],
    'class binds, top declares': ['ran', {}, [], {'C': 'type', 'r': 'gb'}, []],
    'class binds, top declares, live locals': ['ran', {}, [], {'C': 'type', 'r': 'gb'}, []],
    'deep read': ['ran', {}, [], {'f': 'function', 'r': 'gb'}, []],
    'deep read, live locals': ['ran', {}, [], {'f': 'function', 'r': 'gb'}, []],
    'deep local': ['ran', {}, [], {'f': 'function', 'r': 1}, []],
    'deep local, live locals': ['ran', {}, [], {'f': 'function', 'r': 1}, []],
    'param': ['ran', {}, [], {'f': 'function', 'r': 2}, []],
    'param, live locals': ['ran', {}, [], {'f': 'function', 'r': 2}, []],
    'default': ['ran', {}, [], {'f': 'function', 'r': 'gb'}, []],
    'default, live locals': ['ran', {}, [], {'f': 'function', 'r': 'gb'}, []],
    'comp target': ['ran', {}, [], {'r': (['x', 'y'], 'gb')}, []],
    'comp target, live locals': ['ran', {}, [], {'r': (['x', 'y'], 'gb')}, []],
    'gen': ['ran', {}, [], {'r': ['gb']}, []],
    'gen, live locals': ['ran', {}, [], {'r': ['gb']}, []],
    'fn elsewhere declares': ['ran', {'b': 5}, [], {'f': 'function', 'r': 5}, []],
    'fn elsewhere declares, live locals': ['ran', {'b': 5}, [], {'f': 'function', 'r': 5}, []],
    'sibling fn reads': ['ran', {'b': 5}, [], {'f': 'function', 'g': 'function', 'r': 5}, []],
    'sibling fn reads, live locals': ['ran', {'b': 5}, [], {'f': 'function', 'g': 'function', 'r': 5}, []],
    'method': ['ran', {}, [], {'C': 'type', 'r': 'gb'}, []],
    'method, live locals': ['ran', {}, [], {'C': 'type', 'r': 'gb'}, []],
    'declared by a fn not called': ['ran', {}, [], {'f': 'function', 'g': 'function', 'r': 'gb'}, []],
    'declared by a fn not called, live locals': ['ran', {}, [], {'f': 'function', 'g': 'function', 'r': 'gb'}, []],
    'declared by a fn, top read': ['ran', {}, [], {'f': 'function', 'r': 'gb'}, []],
    'declared by a fn, top read, live locals': ['ran', {}, [], {'f': 'function', 'r': 'gb'}, []],
    'decorated': ['ran', {'b': 'function'}, [], {'d': 'function', 'r': ('d', 1)}, []],
    'decorated, live locals': ['ran', {'b': 'function'}, [], {'d': 'function', 'r': ('d', 1)}, []],
    'aug new': ["NameError: name 'zz' is not defined", {}, [], {}, []],
    'aug new, live locals': ["NameError: name 'zz' is not defined", {}, [], {}, []],
    'aug in class': ['ran', {'k': 2}, [], {'C': 'type', 'r': 2}, []],
    'aug in class, live locals': ['ran', {'k': 2}, [], {'C': 'type', 'r': 2}, []],
    'fn declares, top stores': ['ran', {'b': 7}, [], {'f': 'function', 'r': (7, 7)}, []],
    'fn declares, top stores, live locals': ['ran', {'b': 7}, [], {'f': 'function', 'r': (7, 7)}, []],
    'fn declares, top def': ['ran', {'h': 'function'}, [], {'f': 'function', 'r': (3, 3)}, []],
    'fn declares, top def, live locals': ['ran', {'h': 'function'}, [], {'f': 'function', 'r': (3, 3)}, []],
    'fn declares, top for': ['ran', {'i': 2}, [], {'f': 'function', 'r': (2, 2)}, []],
    'fn declares, top for, live locals': ['ran', {'i': 2}, [], {'f': 'function', 'r': (2, 2)}, []],
    'fn declares, top aug': ['ran', {'k': 2}, [], {'f': 'function', 'r': 2}, []],
    'fn declares, top aug, live locals': ['ran', {'k': 2}, [], {'f': 'function', 'r': 2}, []],
    'fn declares, top del': ['ran', {}, ['b'], {'f': 'function', 'r': (False, True)}, []],
    'fn declares, top del, live locals': ['ran', {}, ['b'], {'f': 'function', 'r': (False, False)}, []],
    'class declares, top stores': ['ran', {'b': 7}, [], {'C': 'type', 'r': 7}, []],
    'class declares, top stores, live locals': ['ran', {'b': 7}, [], {'C': 'type', 'r': 7}, []],
    'fn declares, other local': ['ran', {}, [], {'f': 'function', 'g': 'function', 'r': (2, 'gb')}, []],
    'fn declares, other local, live locals': ['ran', {}, [], {'f': 'function', 'g': 'function', 'r': (2, 'gb')}, []],
    'fn declares, except': ['ran', {}, [], {'f': 'function', 'r': ('ZeroDivisionError', True, False)}, []],
    'fn declares, except, live locals': ['ran', {}, [], {'f': 'function', 'r': ('ZeroDivisionError', True, False)}, []],
    'attr of': ['ran', {}, [], {'r': 'GB'}, []],
    'attr of, live locals': ['ran', {}, [], {'r': 'GB'}, []],
    'call of deleted': ["NameError: name 'k2' is not defined", {}, ['k2'], {}, []],
    'call of deleted, live locals': ["NameError: name 'k2' is not defined", {}, ['k2'], {}, []],
    'builtin in locals': ['ran', {}, [], {'r': 2}, []],
    'builtin in locals, live locals': ['ran', {}, [], {'r': 2}, []],
    'str': ['ran', {}, [], {'r': '1'}, []],
    'str, live locals': ['ran', {}, [], {'r': '1'}, []],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
