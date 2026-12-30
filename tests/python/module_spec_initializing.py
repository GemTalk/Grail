"""A module's __spec__._initializing is true while its import runs (#3582).

CPython's _load_unlocked sets it on the spec before the module's body and
clears it after, and the errors that say "partially initialized module" read
it.  A reload and a module made by module_from_spec leave it alone.  Grail had
no such attribute and asked which bodies were running instead, so a module
being reloaded was called partially initialized.

Each check writes its modules to a fresh directory on sys.path, written <d> in
the answers.  Every EXPECTED value was produced by running this file under
CPython 3.14 (``--emit``).
"""

import importlib
import importlib.abc
import importlib.util
import os
import shutil
import sys
import tempfile
import types


def outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def state(spec):
    return getattr(spec, '_initializing', 'absent')


def in_tree(files, use):
    """Write files into a new sys.path directory and answer use()."""
    root = os.path.realpath(tempfile.mkdtemp())
    sys.path.insert(0, root)
    importlib.invalidate_caches()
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
            if k.startswith('specinit_'):
                del sys.modules[k]
        shutil.rmtree(root, ignore_errors=True)


def clean(value, root):
    if isinstance(value, str):
        return value.replace(root, '<d>')
    if isinstance(value, tuple):
        return tuple(clean(v, root) for v in value)
    return value


READ = 'state = getattr(__spec__, "_initializing", "absent")\n'


def during_and_after_an_import():
    def use():
        import specinit_a
        return (specinit_a.state, state(specinit_a.__spec__),
                '_initializing' in vars(specinit_a.__spec__))
    return in_tree({'specinit_a.py': READ}, use)


def in_a_cycle():
    def use():
        import specinit_b1
        return specinit_b1.seen
    return in_tree({
        'specinit_b1.py': 'import specinit_b2\nseen = specinit_b2.seen\n',
        'specinit_b2.py': ('import specinit_b1\n'
                           'seen = specinit_b1.__spec__._initializing\n'),
    }, use)


def after_an_import_that_fails():
    def use():
        try:
            import specinit_c
        except ZeroDivisionError as e:
            return (e.spec._initializing, 'specinit_c' in sys.modules)
    return in_tree({'specinit_c.py': (
        'e = ZeroDivisionError()\ne.spec = __spec__\nraise e\n')}, use)


SELF_READ = ('import %s as m\n' + READ
             + 'try:\n    m.missing\n'
               'except AttributeError as e:\n    message = str(e)\n')


def during_a_reload():
    def use():
        import specinit_d
        first = (specinit_d.state, specinit_d.message)
        importlib.reload(specinit_d)
        return first, (specinit_d.state, specinit_d.message)
    return in_tree({'specinit_d.py': SELF_READ % 'specinit_d'}, use)


def a_module_made_from_its_spec():
    def use():
        spec = importlib.util.find_spec('specinit_e')
        found = state(spec)
        module = importlib.util.module_from_spec(spec)
        made = state(spec)
        spec.loader.exec_module(module)
        return (found, made, module.state, state(spec))
    return in_tree({'specinit_e.py': READ}, use)


def packages():
    def use():
        import specinit_p.sub
        import specinit_n.part
        return (specinit_p.state, specinit_p.sub.state,
                state(specinit_p.__spec__), state(specinit_n.__spec__))
    return in_tree({'specinit_p/__init__.py': READ,
                    'specinit_p/sub.py': READ,
                    'specinit_n/part.py': READ}, use)


def the_errors_read_the_attribute():
    def use():
        import specinit_f as m
        def both():
            def from_import():
                from specinit_f import missing
            return (outcome(lambda: m.missing), outcome(from_import))
        m.__spec__._initializing = True
        on = both()
        m.__spec__._initializing = 0
        off = both()
        del m.__spec__._initializing
        return on, off, both()
    return in_tree({'specinit_f.py': 'x = 1\n'}, use)


def cleared_by_the_body():
    def use():
        import specinit_g
        return specinit_g.message
    return in_tree({'specinit_g.py': (
        '__spec__._initializing = False\n' + SELF_READ % 'specinit_g')}, use)


class Finder(importlib.abc.MetaPathFinder, importlib.abc.Loader):
    """Loads specinit_z by running a Python function as its body."""

    def __init__(self, body, make=importlib.util.spec_from_loader):
        self.body = body
        self.make = make

    def find_spec(self, name, path=None, target=None):
        if name == 'specinit_z':
            return self.make(name, self)

    def create_module(self, spec):
        return None

    def exec_module(self, module):
        self.body(module)


def loaded_by(finder):
    sys.meta_path.insert(0, finder)
    try:
        import specinit_z
        return (specinit_z.during, state(specinit_z.__spec__))
    finally:
        sys.meta_path.remove(finder)
        sys.modules.pop('specinit_z', None)


def note(module):
    module.during = state(module.__spec__)


def a_python_loader():
    return outcome(lambda: loaded_by(Finder(note)))


def a_spec_of_another_class():
    def make(name, loader):
        return types.SimpleNamespace(
            name=name, loader=loader, origin=None, cached=None, parent='',
            submodule_search_locations=None, has_location=False)
    return outcome(lambda: loaded_by(Finder(note, make)))


def modules_with_none():
    return (state(sys.__spec__), types.ModuleType('q').__spec__)


def a_spec_the_program_stores():
    def message(m):
        try:
            m.missing
        except AttributeError as e:
            return str(e)
    spec = importlib.util.spec_from_file_location('specinit_m', '/nowhere/specinit_m.py')
    spec._initializing = True
    made = types.ModuleType('specinit_m')
    found = [message(made)]
    made.__spec__ = spec
    found.append(message(made))
    del made.__spec__
    found.append(message(made))
    made.__spec__ = spec
    found.append(message(made))
    return found


CASES = [
    during_and_after_an_import,
    in_a_cycle,
    after_an_import_that_fails,
    during_a_reload,
    a_module_made_from_its_spec,
    packages,
    the_errors_read_the_attribute,
    cleared_by_the_body,
    a_python_loader,
    a_spec_of_another_class,
    modules_with_none,
    a_spec_the_program_stores,
]

# Each row wrapped, so a raise is that row's answer and the others still count.
RESULTS = {f.__name__: outcome(f) for f in CASES}

EXPECTED = {
    'during_and_after_an_import': (True, False, True),
    'in_a_cycle': True,
    'after_an_import_that_fails': (False, False),
    'during_a_reload': ((True, "partially initialized module 'specinit_d' from '<d>/specinit_d.py' has no attribute 'missing' (most likely due to a circular import)"), ('absent', "module 'specinit_d' has no attribute 'missing'")),
    'a_module_made_from_its_spec': ('absent', 'absent', 'absent', 'absent'),
    'packages': (True, True, False, False),
    'the_errors_read_the_attribute': (("AttributeError: partially initialized module 'specinit_f' from '<d>/specinit_f.py' has no attribute 'missing' (most likely due to a circular import)", "ImportError: cannot import name 'missing' from partially initialized module 'specinit_f' (most likely due to a circular import) (<d>/specinit_f.py)"), ("AttributeError: module 'specinit_f' has no attribute 'missing'", "ImportError: cannot import name 'missing' from 'specinit_f' (<d>/specinit_f.py)"), ("AttributeError: module 'specinit_f' has no attribute 'missing'", "ImportError: cannot import name 'missing' from 'specinit_f' (<d>/specinit_f.py)")),
    'cleared_by_the_body': "module 'specinit_g' has no attribute 'missing'",
    'a_python_loader': (True, False),
    'a_spec_of_another_class': (True, False),
    'modules_with_none': ('absent', None),
    'a_spec_the_program_stores': ["module 'specinit_m' has no attribute 'missing'", "partially initialized module 'specinit_m' from '/nowhere/specinit_m.py' has no attribute 'missing' (most likely due to a circular import)", "module 'specinit_m' has no attribute 'missing'", "partially initialized module 'specinit_m' from '/nowhere/specinit_m.py' has no attribute 'missing' (most likely due to a circular import)"],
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
