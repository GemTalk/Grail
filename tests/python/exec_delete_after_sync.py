"""A name ``exec(src, g)`` binds and then deletes leaves g, even when it had
reached g while the exec ran (#3516).

Grail runs a two-argument exec in a scope of its own and writes what the
source bound into g when the exec returns.  A module-level ``del x`` only
empties x's slot, and the reflect-back took an empty slot that was not seeded
from g for a name the source never bound.  But three things write a name into
g while the exec runs: a ``__globals__`` read of a function the exec made, and
the start and the end of another exec into the same dict.  A name one of them
had written stayed in g after its ``del``, and the next exec into g bound it
again.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.  The pinned rows at the end are what Grail
still answers differently, on purpose.
"""

import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type and message."""
    try:
        return f()
    except Exception as e:
        return [type(e).__name__, str(e)]


def names(g):
    return sorted(k for k in g if k not in ('__builtins__', 'd'))


def run(src, g=None, *read):
    """Run src in g, which src reaches as ``d``.  Answer g's names, then the
    value g holds for each name in read."""
    g = {} if g is None else g
    g['d'] = g
    exec(src, g)
    return names(g) + [g.get(k, '<absent>') for k in read]


def run_raising():
    g = {}
    try:
        exec("def f(): pass\nf.__globals__\ndel f\nraise ValueError\n", g)
    except ValueError:
        pass
    return names(g)


def run_between():
    g = {}
    exec("x = 1\ndef f():\n    global x\n    del x\n", g)
    g['f']()
    exec("seen = 'x' in globals()\n", g)
    return names(g) + [g['seen']]


def run_three():
    g, l = {}, {}
    exec("def f(): pass\nf.__globals__\ndel f\nz = 1\n", g, l)
    return [names(g), names(l)]


def check(label, f):
    r[label] = outcome(f)


check('a __globals__ read, then del', lambda: run(
    "def f(): pass\nf.__globals__\ndel f\n"))
check('del, with nothing writing the dict first', lambda: run(
    "def f(): pass\ndel f\n"))
check('an exec into the same dict binds y, then del y', lambda: run(
    "exec('y = 1', d)\ndel y\n"))
check('x bound before an exec into the same dict, then del x', lambda: run(
    "x = 1\nexec('pass', d)\ndel x\n"))
check('deleted after an exec into the same dict, then another exec', lambda: run(
    "exec('y = 1', d)\ndel y\nexec('pass', d)\n"
    "try:\n    y\n    seen = 'bound'\nexcept NameError:\n    seen = 'NameError'\n",
    None, 'seen'))
check('a __globals__ read, del, then rebind', lambda: run(
    "def f(): pass\nf.__globals__\ndel f\nf = 3\n", None, 'f'))
check('a __globals__ read, del, then a store into the dict', lambda: run(
    "def f(): pass\nf.__globals__\ndel f\nd['f'] = 7\n", None, 'f'))
check('a __globals__ read, del, another read, then the dict', lambda: run(
    "def f(): pass\ndef h(): pass\nf.__globals__\ndel f\nh.__globals__\nseen = 'f' in d\n",
    None, 'seen'))
check('a read, del, a read, the same object bound again, a read', lambda: run(
    "def f(): pass\ndef h(): pass\nk = f\nf.__globals__\ndel f\nh.__globals__\n"
    "f = k\nh.__globals__\nseen = d.get('f') is k\n", None, 'seen'))
check('a seeded name and a written one, both deleted', lambda: run(
    "def f(): pass\nf.__globals__\ndel f\ndel a\n", {'a': 1}))
check('x = None is a binding, not a deletion', lambda: run("x = None\n", None, 'x'))
check('a __globals__ read, del, then raise', run_raising)
check('a function that deletes a global, between two execs', run_between)
check('a globals() read, then del', lambda: run(
    "def f(): pass\nglobals()\ndel f\n"))
check('three arguments: the locals lose the name, the globals never had it', run_three)


EXPECTED = {
    'a __globals__ read, then del': [],
    'del, with nothing writing the dict first': [],
    'an exec into the same dict binds y, then del y': [],
    'x bound before an exec into the same dict, then del x': [],
    'deleted after an exec into the same dict, then another exec': ['seen', 'NameError'],
    'a __globals__ read, del, then rebind': ['f', 3],
    'a __globals__ read, del, then a store into the dict': ['f', 7],
    'a __globals__ read, del, another read, then the dict': ['h', 'seen', False],
    'a read, del, a read, the same object bound again, a read': ['f', 'h', 'k', 'seen', True],
    'a seeded name and a written one, both deleted': [],
    'x = None is a binding, not a deletion': ['x', None],
    'a __globals__ read, del, then raise': [],
    'a function that deletes a global, between two execs': ['f', 'seen', False],
    'a globals() read, then del': [],
    'three arguments: the locals lose the name, the globals never had it': [[], ['z']],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


# -- pinned: what Grail still answers differently ---------------------------

pinned = {
    'a __globals__ read, del, then the dict': outcome(lambda: run(
        "def f(): pass\nf.__globals__\ndel f\nseen = 'f' in d\n", None, 'seen')),
    'a binding, then the dict': outcome(lambda: run(
        "x = 1\nseen = 'x' in d\n", None, 'seen')),
}

KNOWN_DIVERGENCES = {
    # CPython: ['seen', False].  The dict hears of a deletion, as of a binding, only when the
    # exec returns, a __globals__ read brings it up to date, or another exec into it starts or
    # ends -- not when the source reads it (#3530).
    'a __globals__ read, del, then the dict': ['seen', True],
    # CPython: ['seen', 'x', True].  The same for a binding (#3530).
    'a binding, then the dict': ['seen', 'x', False],
}


def stale_pins():
    """The pinned rows Grail no longer answers as pinned: fixed, so move them to EXPECTED."""
    return ['%s: got %r, pinned %r' % (k, pinned[k], v)
            for k, v in KNOWN_DIVERGENCES.items() if pinned[k] != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
        for k in pinned:
            print('PINNED %r: %r,' % (k, pinned[k]))
    else:
        for k in EXPECTED:
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in [k for k in r if k not in EXPECTED]:
            print('FAIL %s is not in EXPECTED' % extra)
        for k, grail in KNOWN_DIVERGENCES.items():
            print('%-5s %s: %r' % ('OK' if pinned[k] == grail else 'XFAIL', k, pinned[k]))
