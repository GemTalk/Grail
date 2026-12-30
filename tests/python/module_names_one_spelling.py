"""Two module names one Smalltalk class name would spell are two modules (#2747).

Grail backs each module with a GemStone class named after it, and a class name
has no ``.``: ``pkg.sub`` and ``pkg_sub`` were both the class pkg_sub.  Building
one recompiled the other's methods.  A module that imported its twin lost the
part of its body not yet run, with no error: of the 402 statements below, 314
ran, and f was never defined.

Each pair is imported in both orders, under names of its own, since which of the
two gets the plain spelling depends on which came first.  The bodies are long so
that each is compiled as several methods.

EXPECTED is CPython 3.14's output, printed by ``--emit``.
"""

import importlib
import os
import shutil
import sys
import tempfile

LINES = 400


def body(name, twin=None):
    """A module that says who it is, imports its twin partway, and runs on."""
    lines = ['NAME = %r' % name, 'R = []']
    if twin:
        lines += ['import ' + twin]
    lines += ['R.append(%d)' % i for i in range(LINES)]
    lines += ['def who(): return NAME, __name__', 'class C: pass', 'END = True']
    return '\n'.join(lines) + '\n'


def write(root, name, text):
    """The file of a module, its parent packages made as needed."""
    parts = name.split('.')
    d = root
    for p in parts[:-1]:
        d = os.path.join(d, p)
        os.makedirs(d, exist_ok=True)
        open(os.path.join(d, '__init__.py'), 'a').close()
    with open(os.path.join(d, parts[-1] + '.py'), 'w') as f:
        f.write(text)


def state(m):
    """What m holds, or what it is missing when its body did not finish."""
    try:
        return (m.__name__, m.NAME, len(m.R), m.who(), m.C.__module__, m.END)
    except AttributeError as exc:
        return len(m.R), str(exc)


PAIRS = {
    'the module with _ imports the dotted one': ('mnos1_sub', 'mnos1.sub'),
    'the dotted one imports the module with _': ('mnos2.sub', 'mnos2_sub'),
    'two dotted names': ('mnos3.a_b', 'mnos3_a.b'),
}


def results():
    out = {}
    root = tempfile.mkdtemp()
    saved = sys.dont_write_bytecode
    sys.dont_write_bytecode = True
    sys.path.insert(0, root)
    try:
        for label, (first, twin) in PAIRS.items():
            write(root, first, body(first, twin))
            write(root, twin, body(twin))
        importlib.invalidate_caches()
        for label, (first, twin) in PAIRS.items():
            a = importlib.import_module(first)
            b = importlib.import_module(twin)
            out[label] = state(a), state(b)
            out[label + ': two modules'] = (a is b, type(a) is type(b),
                                            sys.modules[first] is a,
                                            sys.modules[twin] is b)
            importlib.reload(b)
            out[label + ': the twin reloaded'] = state(a), state(b)
            importlib.reload(a)
            out[label + ': the first reloaded'] = state(a), state(b)
            del sys.modules[first]
            again = importlib.import_module(first)
            out[label + ': the first imported again'] = (
                again is a, state(again), state(a), state(b))
    finally:
        sys.path.remove(root)
        sys.dont_write_bytecode = saved
        for pair in PAIRS.values():
            for name in pair:
                sys.modules.pop(name, None)
                sys.modules.pop(name.partition('.')[0], None)
        shutil.rmtree(root)
    return out


EXPECTED = {
    'the module with _ imports the dotted one':
        (('mnos1_sub', 'mnos1_sub', 400, ('mnos1_sub', 'mnos1_sub'), 'mnos1_sub', True), ('mnos1.sub', 'mnos1.sub', 400, ('mnos1.sub', 'mnos1.sub'), 'mnos1.sub', True)),
    'the module with _ imports the dotted one: two modules':
        (False, True, True, True),
    'the module with _ imports the dotted one: the twin reloaded':
        (('mnos1_sub', 'mnos1_sub', 400, ('mnos1_sub', 'mnos1_sub'), 'mnos1_sub', True), ('mnos1.sub', 'mnos1.sub', 400, ('mnos1.sub', 'mnos1.sub'), 'mnos1.sub', True)),
    'the module with _ imports the dotted one: the first reloaded':
        (('mnos1_sub', 'mnos1_sub', 400, ('mnos1_sub', 'mnos1_sub'), 'mnos1_sub', True), ('mnos1.sub', 'mnos1.sub', 400, ('mnos1.sub', 'mnos1.sub'), 'mnos1.sub', True)),
    'the module with _ imports the dotted one: the first imported again':
        (False, ('mnos1_sub', 'mnos1_sub', 400, ('mnos1_sub', 'mnos1_sub'), 'mnos1_sub', True), ('mnos1_sub', 'mnos1_sub', 400, ('mnos1_sub', 'mnos1_sub'), 'mnos1_sub', True), ('mnos1.sub', 'mnos1.sub', 400, ('mnos1.sub', 'mnos1.sub'), 'mnos1.sub', True)),
    'the dotted one imports the module with _':
        (('mnos2.sub', 'mnos2.sub', 400, ('mnos2.sub', 'mnos2.sub'), 'mnos2.sub', True), ('mnos2_sub', 'mnos2_sub', 400, ('mnos2_sub', 'mnos2_sub'), 'mnos2_sub', True)),
    'the dotted one imports the module with _: two modules':
        (False, True, True, True),
    'the dotted one imports the module with _: the twin reloaded':
        (('mnos2.sub', 'mnos2.sub', 400, ('mnos2.sub', 'mnos2.sub'), 'mnos2.sub', True), ('mnos2_sub', 'mnos2_sub', 400, ('mnos2_sub', 'mnos2_sub'), 'mnos2_sub', True)),
    'the dotted one imports the module with _: the first reloaded':
        (('mnos2.sub', 'mnos2.sub', 400, ('mnos2.sub', 'mnos2.sub'), 'mnos2.sub', True), ('mnos2_sub', 'mnos2_sub', 400, ('mnos2_sub', 'mnos2_sub'), 'mnos2_sub', True)),
    'the dotted one imports the module with _: the first imported again':
        (False, ('mnos2.sub', 'mnos2.sub', 400, ('mnos2.sub', 'mnos2.sub'), 'mnos2.sub', True), ('mnos2.sub', 'mnos2.sub', 400, ('mnos2.sub', 'mnos2.sub'), 'mnos2.sub', True), ('mnos2_sub', 'mnos2_sub', 400, ('mnos2_sub', 'mnos2_sub'), 'mnos2_sub', True)),
    'two dotted names':
        (('mnos3.a_b', 'mnos3.a_b', 400, ('mnos3.a_b', 'mnos3.a_b'), 'mnos3.a_b', True), ('mnos3_a.b', 'mnos3_a.b', 400, ('mnos3_a.b', 'mnos3_a.b'), 'mnos3_a.b', True)),
    'two dotted names: two modules':
        (False, True, True, True),
    'two dotted names: the twin reloaded':
        (('mnos3.a_b', 'mnos3.a_b', 400, ('mnos3.a_b', 'mnos3.a_b'), 'mnos3.a_b', True), ('mnos3_a.b', 'mnos3_a.b', 400, ('mnos3_a.b', 'mnos3_a.b'), 'mnos3_a.b', True)),
    'two dotted names: the first reloaded':
        (('mnos3.a_b', 'mnos3.a_b', 400, ('mnos3.a_b', 'mnos3.a_b'), 'mnos3.a_b', True), ('mnos3_a.b', 'mnos3_a.b', 400, ('mnos3_a.b', 'mnos3_a.b'), 'mnos3_a.b', True)),
    'two dotted names: the first imported again':
        (False, ('mnos3.a_b', 'mnos3.a_b', 400, ('mnos3.a_b', 'mnos3.a_b'), 'mnos3.a_b', True), ('mnos3.a_b', 'mnos3.a_b', 400, ('mnos3.a_b', 'mnos3.a_b'), 'mnos3.a_b', True), ('mnos3_a.b', 'mnos3_a.b', 400, ('mnos3_a.b', 'mnos3_a.b'), 'mnos3_a.b', True)),
}

RESULTS = results()


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, RESULTS.get(k), v)
            for k, v in EXPECTED.items() if RESULTS.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r:\n        %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            print('%-4s %s: %r' % ('OK' if EXPECTED.get(k) == v else 'FAIL', k, v))
