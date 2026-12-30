"""An import cycle's errors say the module is partially initialized (#3506).

CPython's module_getattro and IMPORT_FROM ask whether the module's import is
still running (``__spec__._initializing``).  If it is, they say "partially
initialized module" and "most likely due to a circular import" instead of only
that a name is missing.

Each check writes its modules to a fresh directory on sys.path; the directory
is written <d> in the messages.  Every EXPECTED value was produced by running
this file under CPython 3.14 (``--emit``).
"""

import importlib.abc
import importlib.util
import os
import shutil
import sys
import tempfile


def outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def in_tree(files, use):
    """Write files into a new sys.path directory and answer use()."""
    root = tempfile.mkdtemp()
    sys.path.insert(0, root)
    try:
        for path, text in files.items():
            path = os.path.join(root, path)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, 'w') as f:
                f.write(text)
        return clean(outcome(use), root)
    finally:
        sys.path.remove(root)
        for k in list(sys.modules):
            if k.startswith('partinit_'):
                del sys.modules[k]
        shutil.rmtree(root, ignore_errors=True)


def clean(value, root):
    if isinstance(value, str):
        return value.replace(root, '<d>')
    if isinstance(value, tuple):
        return tuple(clean(v, root) for v in value)
    return value


def a_module_reading_itself():
    return in_tree({'partinit_a.py': 'import partinit_a as m\nm.missing\n'},
                   lambda: __import__('partinit_a'))


def from_import_in_a_cycle():
    return in_tree({
        'partinit_b1.py': 'from partinit_b2 import a\nb = 1\n',
        'partinit_b2.py': 'from partinit_b1 import b\na = 1\n',
    }, lambda: __import__('partinit_b1'))


def the_import_error_attributes():
    def use():
        try:
            import partinit_c1
        except ImportError as e:
            return (e.name, e.name_from, e.path, e.msg)
    return in_tree({
        'partinit_c1.py': 'from partinit_c2 import a\nb = 1\n',
        'partinit_c2.py': 'from partinit_c1 import b\na = 1\n',
    }, use)


def a_relative_cycle():
    return in_tree({
        'partinit_d/source.py': 'from . import use\nspam = 1\n',
        'partinit_d/use.py': 'from . import source\nsource.spam\n',
    }, lambda: __import__('partinit_d.source'))


def a_package_and_its_submodule_both_loading():
    return in_tree({
        'partinit_e/__init__.py': 'from . import child\n',
        'partinit_e/child.py': 'import partinit_e\npartinit_e.child\n',
    }, lambda: __import__('partinit_e'))


def only_the_submodule_loading():
    return in_tree({
        'partinit_f/__init__.py': '',
        'partinit_f/child.py': 'import partinit_f\npartinit_f.child\n',
    }, lambda: __import__('partinit_f.child'))


def after_the_import():
    def use():
        import partinit_g
        def from_import():
            from partinit_g import missing
        return (outcome(lambda: partinit_g.missing), outcome(from_import))
    return in_tree({'partinit_g.py': 'x = 1\n'}, use)


def getattr_and_hasattr_in_the_body():
    def use():
        import partinit_h
        return (partinit_h.has, partinit_h.default, partinit_h.raised)
    return in_tree({'partinit_h.py': (
        'import partinit_h as m\n'
        'has = hasattr(m, "missing")\n'
        'default = getattr(m, "missing", 5)\n'
        'try:\n    getattr(m, "missing")\n'
        'except AttributeError as e:\n    raised = str(e)\n')}, use)


def a_def_not_reached_yet():
    return in_tree({
        'partinit_i1.py': 'import partinit_i2\ndef later(): pass\n',
        'partinit_i2.py': 'import partinit_i1\npartinit_i1.later\n',
    }, lambda: __import__('partinit_i1'))


def its_own_getattr_hook():
    def use():
        import partinit_j
        return partinit_j.seen
    return in_tree({'partinit_j.py': (
        'import partinit_j as m\n'
        'def __getattr__(name): return "hook " + name\n'
        'seen = m.missing\n')}, use)


def with_no_spec():
    def use():
        import partinit_k
        return (partinit_k.attr, partinit_k.name)
    return in_tree({'partinit_k.py': (
        'import partinit_k as m\n'
        'saved = __spec__\n'
        'del m.__spec__\n'
        'try:\n    m.missing\n'
        'except AttributeError as e:\n    attr = str(e)\n'
        'try:\n    from partinit_k import missing\n'
        'except ImportError as e:\n    name = str(e)\n'
        '__spec__ = saved\n')}, use)


class Finder(importlib.abc.MetaPathFinder, importlib.abc.Loader):
    """Loads partinit_z by running a Python function as its body."""

    def __init__(self, body):
        self.body = body

    def find_spec(self, name, path=None, target=None):
        if name == 'partinit_z':
            return importlib.util.spec_from_loader(name, self)

    def create_module(self, spec):
        return None

    def exec_module(self, module):
        self.body(module)


def loaded_by(body):
    finder = Finder(body)
    sys.meta_path.insert(0, finder)
    try:
        import partinit_z
        return partinit_z.seen
    finally:
        sys.meta_path.remove(finder)
        sys.modules.pop('partinit_z', None)


def read_both(module):
    def from_import():
        from partinit_z import missing
    return (outcome(lambda: module.missing), outcome(from_import))


def a_loader_with_no_file():
    def body(module):
        module.seen = read_both(module)
    return outcome(lambda: loaded_by(body))


def a_loader_that_sets_file():
    # The spec names no file: only IMPORT_FROM falls back on __file__.
    def body(module):
        module.__file__ = '/nowhere/z.py'
        module.seen = read_both(module)
    return outcome(lambda: loaded_by(body))


def after_a_loader():
    def body(module):
        module.seen = lambda: read_both(module)
    def use():
        finder = Finder(body)
        sys.meta_path.insert(0, finder)
        try:
            import partinit_z
            return partinit_z.seen()
        finally:
            sys.meta_path.remove(finder)
            sys.modules.pop('partinit_z', None)
    return outcome(use)


CASES = [
    a_module_reading_itself,
    from_import_in_a_cycle,
    the_import_error_attributes,
    a_relative_cycle,
    a_package_and_its_submodule_both_loading,
    only_the_submodule_loading,
    after_the_import,
    getattr_and_hasattr_in_the_body,
    a_def_not_reached_yet,
    its_own_getattr_hook,
    with_no_spec,
    a_loader_with_no_file,
    a_loader_that_sets_file,
    after_a_loader,
]

# Each row wrapped, so a raise is that row's answer and the others still count.
RESULTS = {f.__name__: outcome(f) for f in CASES}

EXPECTED = {
    'a_module_reading_itself': "AttributeError: partially initialized module 'partinit_a' from '<d>/partinit_a.py' has no attribute 'missing' (most likely due to a circular import)",
    'from_import_in_a_cycle': "ImportError: cannot import name 'b' from partially initialized module 'partinit_b1' (most likely due to a circular import) (<d>/partinit_b1.py)",
    'the_import_error_attributes': ('partinit_c1', 'b', '<d>/partinit_c1.py', "cannot import name 'b' from partially initialized module 'partinit_c1' (most likely due to a circular import) (<d>/partinit_c1.py)"),
    'a_relative_cycle': "AttributeError: partially initialized module 'partinit_d.source' from '<d>/partinit_d/source.py' has no attribute 'spam' (most likely due to a circular import)",
    'a_package_and_its_submodule_both_loading': "AttributeError: partially initialized module 'partinit_e' from '<d>/partinit_e/__init__.py' has no attribute 'child' (most likely due to a circular import)",
    'only_the_submodule_loading': "AttributeError: cannot access submodule 'child' of module 'partinit_f' (most likely due to a circular import)",
    'after_the_import': ("AttributeError: module 'partinit_g' has no attribute 'missing'", "ImportError: cannot import name 'missing' from 'partinit_g' (<d>/partinit_g.py)"),
    'getattr_and_hasattr_in_the_body': (False, 5, "partially initialized module 'partinit_h' from '<d>/partinit_h.py' has no attribute 'missing' (most likely due to a circular import)"),
    'a_def_not_reached_yet': "AttributeError: partially initialized module 'partinit_i1' from '<d>/partinit_i1.py' has no attribute 'later' (most likely due to a circular import)",
    'its_own_getattr_hook': 'hook missing',
    'with_no_spec': ("module 'partinit_k' has no attribute 'missing'", "cannot import name 'missing' from 'partinit_k' (unknown location)"),
    'a_loader_with_no_file': ("AttributeError: partially initialized module 'partinit_z' has no attribute 'missing' (most likely due to a circular import)", "ImportError: cannot import name 'missing' from partially initialized module 'partinit_z' (most likely due to a circular import)"),
    'a_loader_that_sets_file': ("AttributeError: partially initialized module 'partinit_z' has no attribute 'missing' (most likely due to a circular import)", "ImportError: cannot import name 'missing' from partially initialized module 'partinit_z' (most likely due to a circular import) (/nowhere/z.py)"),
    'after_a_loader': ("AttributeError: module 'partinit_z' has no attribute 'missing'", "ImportError: cannot import name 'missing' from 'partinit_z' (unknown location)"),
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
