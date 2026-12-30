"""A namespace package deleted from sys.modules is built again (#3572).

Grail answered the package its parent still held, with the submodules the old
one had, so ``from . import x`` in the new import found the old ``x`` and did
not run its body.  A regular package was already built again.

Each check writes its packages to a fresh directory on sys.path.  Every
EXPECTED value was produced by running this file under CPython 3.14
(``--emit``).
"""

import importlib
import os
import shutil
import sys
import tempfile


def outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def forget(prefix):
    for name in list(sys.modules):
        if name == prefix or name.startswith(prefix + '.'):
            del sys.modules[name]


def in_tree(top, files, use):
    """Write files into a new sys.path directory and answer use(root)."""
    root = tempfile.mkdtemp()
    sys.path.insert(0, root)
    try:
        for path, text in files.items():
            path = os.path.join(root, path)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, 'w') as f:
                f.write(text)
        return use(root)
    finally:
        sys.path.remove(root)
        forget(top)
        shutil.rmtree(root, ignore_errors=True)


def a_new_package_without_the_old_submodules():
    def use(root):
        import nsagain_a.ns.mod
        old = sys.modules['nsagain_a.ns']
        forget('nsagain_a.ns')
        import nsagain_a.ns
        new = sys.modules['nsagain_a.ns']
        return (new is old, hasattr(new, 'mod'), hasattr(old, 'mod'), nsagain_a.ns is new)
    return in_tree('nsagain_a', {
        'nsagain_a/__init__.py': '', 'nsagain_a/ns/mod.py': ''}, use)


def the_submodule_runs_again():
    def use(root):
        import nsagain_b.ns.mod as first
        first.mark = 1
        forget('nsagain_b.ns')
        import nsagain_b.ns.mod as second
        return (second is first, hasattr(second, 'mark'))
    return in_tree('nsagain_b', {
        'nsagain_b/__init__.py': '', 'nsagain_b/ns/mod.py': ''}, use)


def a_cycle_after_the_same_modules_loaded():
    # test_import's test_crossreference1 and then test_crossreference2.
    def use(root):
        import nsagain_c.ns.use
        forget('nsagain_c.ns')
        try:
            import nsagain_c.ns.source
            return 'no error'
        except AttributeError:
            return 'AttributeError'
    return in_tree('nsagain_c', {
        'nsagain_c/__init__.py': '',
        'nsagain_c/ns/source.py': 'from . import use\nspam = 1\n',
        'nsagain_c/ns/use.py': 'from . import source\nsource.spam\n'}, use)


def a_namespace_package_in_a_namespace_package():
    def use(root):
        import nsagain_d.mid.ns.mod
        old = sys.modules['nsagain_d.mid.ns']
        forget('nsagain_d.mid.ns')
        import nsagain_d.mid.ns
        new = sys.modules['nsagain_d.mid.ns']
        return (new is old, hasattr(new, 'mod'))
    return in_tree('nsagain_d', {'nsagain_d/mid/ns/mod.py': ''}, use)


def deleted_twice():
    def use(root):
        seen = []
        for i in range(3):
            import nsagain_e.ns.mod
            seen.append(sys.modules['nsagain_e.ns'])
            forget('nsagain_e.ns')
        return len({id(m) for m in seen})
    return in_tree('nsagain_e', {
        'nsagain_e/__init__.py': '', 'nsagain_e/ns/mod.py': ''}, use)


def not_deleted():
    def use(root):
        import nsagain_f.ns.mod
        old = sys.modules['nsagain_f.ns']
        import nsagain_f.ns
        from nsagain_f import ns
        return (nsagain_f.ns is old, ns is old, importlib.import_module('nsagain_f.ns') is old)
    return in_tree('nsagain_f', {
        'nsagain_f/__init__.py': '', 'nsagain_f/ns/mod.py': ''}, use)


def from_import_reads_the_parent():
    # ``from pkg import ns`` finds the attribute the parent still has, and
    # imports nothing.
    def use(root):
        import nsagain_g.ns
        old = sys.modules['nsagain_g.ns']
        forget('nsagain_g.ns')
        from nsagain_g import ns
        return (ns is old, 'nsagain_g.ns' in sys.modules)
    return in_tree('nsagain_g', {
        'nsagain_g/__init__.py': '', 'nsagain_g/ns/mod.py': ''}, use)


CASES = [
    a_new_package_without_the_old_submodules,
    the_submodule_runs_again,
    a_cycle_after_the_same_modules_loaded,
    a_namespace_package_in_a_namespace_package,
    deleted_twice,
    not_deleted,
    from_import_reads_the_parent,
]

# Each row wrapped, so a raise is that row's answer and the others still count.
RESULTS = {f.__name__: outcome(f) for f in CASES}

EXPECTED = {
    'a_new_package_without_the_old_submodules': (False, False, True, True),
    'the_submodule_runs_again': (False, False),
    'a_cycle_after_the_same_modules_loaded': 'AttributeError',
    'a_namespace_package_in_a_namespace_package': (False, False),
    'deleted_twice': 3,
    'not_deleted': (True, True, True),
    'from_import_reads_the_parent': (True, False),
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
