"""A module-level ``global x`` changes nothing about how x is bound (#3793).

At the top level of exec()'s source, or of a module, every name is a global already.
CPython allows the declaration there and it has no effect.  In Grail a ``def``, a
``class`` or an ``import`` of the name then did not compile when exec() ran the source.
"""
import os
import shutil
import sys
import tempfile

r = {}


def names(d):
    return sorted(k for k in d if k != '__builtins__')


def ran(src, *spaces):
    spaces = spaces or ({},)
    try:
        exec(src, *spaces)
    except Exception as e:
        return type(e).__name__, str(e)
    return [names(d) for d in spaces] + [spaces[0].get('seen')]


BINDINGS = {
    'assignment': 'h = 1',
    'def': 'def h(): return 1',
    'class': 'class h: pass',
    'import as': 'import sys as h',
    'from import': 'from sys import path as h',
    'import': 'import h',
    'for': 'for h in 1, 2: pass',
    'with': 'import contextlib\nwith contextlib.nullcontext(3) as h: pass',
    'walrus': '(h := 4)',
    'augmented': 'h = 1\nh += 1',
    'unpacked': 'h, *k = 1, 2, 3',
    'except': 'try: 1/0\nexcept ZeroDivisionError as h: seen = str(h)',
    'match': 'match 5:\n    case h: pass',
    'def deleted': 'def h(): pass\ndel h',
    'type': 'type h = int',
    'conditional def': 'if 1:\n    def h(): return h',
}
USES = "\ndef read(): return type(h).__name__\nseen = read()\n"

sys.modules['h'] = sys
for label, source in BINDINGS.items():
    uses = '' if label in ('except', 'def deleted') else USES
    r[label] = ran('global h\n' + source + uses)
    if label != 'except':
        r[label + ', two spaces'] = ran('global h\n' + source + '\n', {}, {})
del sys.modules['h']

r['two names'] = ran('global a, b\ndef a(): return b()\ndef b(): return 7\nseen = a()\n')
r['in a function too'] = ran('global h\ndef h(): return 1\ndef again():\n    global h\n    def h(): return 2\nagain()\nseen = h()\n')
r['in a class body'] = ran('global h\nclass C:\n    global h\n    def h(self=0): return 3\nseen = h(), hasattr(C, "h")\n')
r['never bound'] = ran('global h\nseen = "h" in globals()\n')
r['read unbound'] = ran('global h\nh\n')


def from_a_file():
    d = tempfile.mkdtemp()
    sys.path.insert(0, d)
    try:
        with open(os.path.join(d, 'global_at_top_mod.py'), 'w') as f:
            f.write('global h, K\ndef h(): return K\nclass K: x = 1\nimport sys as s\n')
        import global_at_top_mod as m
        first = m.h().x
        m.K = 5
        return first, m.h()
    finally:
        sys.path.remove(d)
        shutil.rmtree(d)


r['from a file'] = from_a_file()


EXPECTED = {
    'assignment': [['h', 'read', 'seen'], 'int'],
    'assignment, two spaces': [['h'], [], None],
    'def': [['h', 'read', 'seen'], 'function'],
    'def, two spaces': [['h'], [], None],
    'class': [['h', 'read', 'seen'], 'type'],
    'class, two spaces': [['h'], [], None],
    'import as': [['h', 'read', 'seen'], 'module'],
    'import as, two spaces': [['h'], [], None],
    'from import': [['h', 'read', 'seen'], 'list'],
    'from import, two spaces': [['h'], [], None],
    'import': [['h', 'read', 'seen'], 'module'],
    'import, two spaces': [['h'], [], None],
    'for': [['h', 'read', 'seen'], 'int'],
    'for, two spaces': [['h'], [], None],
    'with': [['contextlib', 'h', 'read', 'seen'], 'int'],
    'with, two spaces': [['h'], ['contextlib'], None],
    'walrus': [['h', 'read', 'seen'], 'int'],
    'walrus, two spaces': [['h'], [], None],
    'augmented': [['h', 'read', 'seen'], 'int'],
    'augmented, two spaces': [['h'], [], None],
    'unpacked': [['h', 'k', 'read', 'seen'], 'int'],
    'unpacked, two spaces': [['h'], ['k'], None],
    'except': [['seen'], 'division by zero'],
    'match': [['h', 'read', 'seen'], 'int'],
    'match, two spaces': [['h'], [], None],
    'def deleted': [[], None],
    'def deleted, two spaces': [[], [], None],
    'type': [['h', 'read', 'seen'], 'TypeAliasType'],
    'type, two spaces': [['h'], [], None],
    'conditional def': [['h', 'read', 'seen'], 'function'],
    'conditional def, two spaces': [['h'], [], None],
    'two names': [['a', 'b', 'seen'], 7],
    'in a function too': [['again', 'h', 'seen'], 2],
    'in a class body': [['C', 'h', 'seen'], (3, False)],
    'never bound': [['seen'], False],
    'read unbound': ('NameError', "name 'h' is not defined"),
    'from a file': (1, 5),
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
