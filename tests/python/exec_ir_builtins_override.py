"""Fixture: code exec'd with its own ``__builtins__'' reads THOSE builtins.

CPython takes a piece of code's builtins from its globals, so
``exec(src, {'__builtins__': {...}})'' runs src against the mapping it was
given: a name the mapping binds is that value, a name it lacks is a NameError,
an import goes through the mapping's ``__import__''.  Grail binds many builtins
when it compiles -- a call of ``len'' or ``print'' is a direct send to the one
real builtins object -- so a doit compiled under an override has to turn every
such shortcut off and read the name when it runs.

Doits run through the IR path on the IR arm (plan P5.2), whose emitters make
those shortcuts too, so the risk is an IR emitter that forgets to ask.  The
checks shadow ``len'', ``print'' and ``__import__'' in each place a name is
read: a call, a value read, a def, a lambda, a comprehension, an import
statement and a from-import.

``super'' is pinned rather than checked: Grail compiles it specially, on both
arms, and reads the real one whatever the override says (KNOWN_DIVERGENCES).

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import sys

RESULTS = {}


def run(src, builtins_map, **extra):
    g = {'__builtins__': builtins_map}
    g.update(extra)
    try:
        exec(src, g)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)
    return g.get('r', '<unset>')


def call_log():
    seen = []

    def record(*args, **kw):
        seen.append((args, sorted(kw.items())))
        return 'recorded'
    return seen, record


# len
RESULTS['len call, shadowed'] = run("r = len('abc')", {'len': lambda s: 99})
RESULTS['len call, missing'] = run("r = len('abc')", {})
RESULTS['len value read, shadowed'] = run("r = len", {'len': 7})
RESULTS['len value read, missing'] = run("r = len", {})
RESULTS['len in a def'] = run("def f(s):\n    return len(s)\nr = f('abcd')", {'len': lambda s: -1})
RESULTS['len in a lambda'] = run("f = lambda s: len(s)\nr = f('ab')", {'len': lambda s: -2})
RESULTS['len in a comprehension'] = run(
    "r = [len(x) for x in ('a', 'bb')]", {'len': lambda s: s * 2})
RESULTS['len as a value in a def'] = run(
    "def f():\n    return len\nr = f()", {'len': 'not-len'})
RESULTS['len arity the real one refuses'] = run(
    "r = len(1, 2, 3)", {'len': lambda *a: sum(a)})

# print
seen, record = call_log()
RESULTS['print call, shadowed'] = (run("r = print('hi', 1, sep='-')", {'print': record}), seen)
RESULTS['print call, missing'] = run("print('hi')", {})
seen, record = call_log()
RESULTS['print in a def'] = (run("def f():\n    print('x')\nf()\nr = 1", {'print': record}), seen)

# __import__
imports = []


def fake_import(name, globals=None, locals=None, fromlist=(), level=0):
    imports.append((name, tuple(fromlist or ()), level))
    return 'module ' + name


RESULTS['import, shadowed __import__'] = (run("import os\nr = os", {'__import__': fake_import}), list(imports))
imports.clear()
RESULTS['dotted import, shadowed __import__'] = (
    run("import os.path\nr = os", {'__import__': fake_import}), list(imports))
imports.clear()
RESULTS['import as, shadowed __import__'] = (
    run("import json as j\nr = j", {'__import__': fake_import}), list(imports))
imports.clear()


class Box:
    path = 'the-path'


def box_import(name, globals=None, locals=None, fromlist=(), level=0):
    imports.append((name, tuple(fromlist or ()), level))
    return Box


RESULTS['from-import, shadowed __import__'] = (
    run("from os import path\nr = path", {'__import__': box_import}), list(imports))
imports.clear()
RESULTS['import, missing __import__'] = run("import os\nr = os", {})
RESULTS['import in a def, shadowed __import__'] = (
    run("def f():\n    import sys\n    return sys\nr = f()", {'__import__': fake_import}), list(imports))
imports.clear()

# the override does not leak: a doit without one reads the real builtins
RESULTS['no override afterwards'] = run("r = (len('abc'), callable(print))", __builtins__)
RESULTS['a name the doit binds beats the override'] = run(
    "len = lambda s: 'bound'\nr = len('x')", {'len': lambda s: 'override'})
RESULTS['a name the globals bind beats the override'] = run(
    "r = len('x')", {'len': lambda s: 'override'}, len=lambda s: 'global')


EXPECTED = {
    'len call, shadowed': 99,
    'len call, missing': "NameError: name 'len' is not defined",
    'len value read, shadowed': 7,
    'len value read, missing': "NameError: name 'len' is not defined",
    'len in a def': -1,
    'len in a lambda': -2,
    'len in a comprehension': ['aa', 'bbbb'],
    'len as a value in a def': 'not-len',
    'len arity the real one refuses': 6,
    'print call, shadowed': ('recorded', [(('hi', 1), [('sep', '-')])]),
    'print call, missing': "NameError: name 'print' is not defined",
    'print in a def': (1, [(('x',), [])]),
    'import, shadowed __import__': ('module os', [('os', (), 0)]),
    'dotted import, shadowed __import__': ('module os.path', [('os.path', (), 0)]),
    'import as, shadowed __import__': ('module json', [('json', (), 0)]),
    'from-import, shadowed __import__': ('the-path', [('os', ('path',), 0)]),
    'import, missing __import__': 'ImportError: __import__ not found',
    'import in a def, shadowed __import__': ('module sys', [('sys', (), 0)]),
    'no override afterwards': (3, True),
    'a name the doit binds beats the override': 'bound',
    'a name the globals bind beats the override': 'global',
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


# -- pinned: what Grail still answers differently ---------------------------

def kind(v):
    if v is super:
        return 'the builtin super'
    if isinstance(v, super):
        return 'a super object'
    return v


pinned = {
    'super value read, shadowed': kind(run("r = super", {'super': 42})),
    'super call, shadowed': kind(run("r = super(T, 5)", {'super': lambda *a: ('sup', a)}, T=int)),
    'super call, missing': kind(run("r = super(T, 5)", {}, T=int)),
    'super in a def': kind(run("def f():\n    return super\nr = f()", {'super': 'mine'})),
}

KNOWN_DIVERGENCES = {
    # CPython: 42, ('sup', (int, 5)), "NameError: name 'super' is not defined" and 'mine'.
    # A read or a call of ``super'' is compiled to the real super on both arms, so the
    # override is never asked (SUPER_ISSUE).
    'super value read, shadowed': 'the builtin super',
    'super call, shadowed': 'a super object',
    'super call, missing': 'a super object',
    'super in a def': 'the builtin super',
}


def stale_pins():
    """The pinned rows Grail no longer answers as pinned: fixed, so move them to EXPECTED."""
    return ['%s: got %r, pinned %r' % (k, pinned[k], v)
            for k, v in KNOWN_DIVERGENCES.items() if pinned[k] != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
        for k in pinned:
            print('PINNED %r: %r,' % (k, pinned[k]))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
        for k, grail in KNOWN_DIVERGENCES.items():
            print('%-5s %s: %r' % ('OK' if pinned[k] == grail else 'XFAIL', k, pinned[k]))
