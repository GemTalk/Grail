"""Fixture: a meta-path loader whose exec_module raises, and reload()'s checks.

CPython's _load_unlocked (Lib/importlib/_bootstrap.py) registers a module in
sys.modules, runs ``spec.loader.exec_module(module)'', and when that raises
deletes ``sys.modules[spec.name]`` -- that name only -- and re-raises.  So a
package whose ``__init__'' imports a submodule and then fails leaves the
submodule and not the package, and the next import of the submodule runs the
package's body again and fails again (test_importlib's ParentModuleTests).
Grail left the package registered, so the next import answered it half-built.

importlib.reload() checks its argument before it re-executes anything: the
name is ``__spec__.name`` or ``__name__``, and an object with neither is a
TypeError (gh-125519); the module must be the one sys.modules holds; a module
with no spec that no finder finds is a ModuleNotFoundError (bpo-29851).

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import importlib
import importlib.abc
import importlib.machinery
import sys
import types


class SourceFinder(importlib.abc.MetaPathFinder, importlib.abc.Loader):
    """Finds the names in ``sources'' and runs each one's source in its module."""

    def __init__(self, sources, packages=()):
        self.sources = sources
        self.packages = set(packages)

    def find_spec(self, name, path=None, target=None):
        if name not in self.sources:
            return None
        return importlib.machinery.ModuleSpec(
            name, self, is_package=name in self.packages)

    def create_module(self, spec):
        return None

    def exec_module(self, module):
        source = self.sources[module.__name__]
        if callable(source):
            source(module)
        else:
            exec(source, module.__dict__)


def using(finder, names, body):
    sys.meta_path.insert(0, finder)
    try:
        return body()
    finally:
        sys.meta_path.remove(finder)
        for name in names:
            sys.modules.pop(name, None)


def attempt(name):
    try:
        __import__(name)
        return 'imported'
    except Exception as exc:
        return type(exc).__name__


def in_modules(*names):
    return [name in sys.modules for name in names]


R = {}

# A package that imports its submodule and then raises: the package goes, the
# submodule stays, and importing the submodule again runs the package's body
# again.
names = ['zzmlf_a', 'zzmlf_a.child']
R['parent_raises_after_importing_child'] = using(
    SourceFinder({'zzmlf_a': 'import zzmlf_a.child\n1/0\n', 'zzmlf_a.child': 'X = 1\n'},
                 packages=['zzmlf_a']),
    names,
    lambda: [attempt('zzmlf_a'), in_modules(*names),
             attempt('zzmlf_a.child'), in_modules(*names)])

# The same with a relative import of the submodule.
names = ['zzmlf_b', 'zzmlf_b.child']
R['parent_raises_after_relative_import'] = using(
    SourceFinder({'zzmlf_b': 'from . import child\n1/0\n', 'zzmlf_b.child': 'X = 1\n'},
                 packages=['zzmlf_b']),
    names,
    lambda: [attempt('zzmlf_b'), in_modules(*names),
             attempt('zzmlf_b.child'), in_modules(*names)])

# A subpackage that imports a sibling of itself relatively, then raises: the
# subpackage goes, its parent stays.
names = ['zzmlf_c', 'zzmlf_c.sub', 'zzmlf_c.sub.mod']
R['subpackage_raises_after_double_relative_import'] = using(
    SourceFinder({'zzmlf_c': '', 'zzmlf_c.sub': 'from ..sub import mod\n1/0\n',
                  'zzmlf_c.sub.mod': 'X = 1\n'},
                 packages=['zzmlf_c', 'zzmlf_c.sub']),
    names,
    lambda: [attempt('zzmlf_c.sub'), in_modules(*names)])


# A submodule that raises is not left bound on its package either.
def failed_submodule():
    import zzmlf_d
    outcome = attempt('zzmlf_d.bad')
    return [outcome, 'bad' in vars(zzmlf_d), in_modules('zzmlf_d', 'zzmlf_d.bad')]


names = ['zzmlf_d', 'zzmlf_d.bad']
R['failed_submodule_is_not_bound_on_its_package'] = using(
    SourceFinder({'zzmlf_d': 'KEEP = 1\n', 'zzmlf_d.bad': 'raise KeyError(1)\n'},
                 packages=['zzmlf_d']),
    names, failed_submodule)


# exec_module may replace its sys.modules entry; a failure removes whatever is
# there, as CPython deletes sys.modules[spec.name].
def replace_then_fail(module):
    sys.modules[module.__name__] = types.ModuleType(module.__name__)
    raise LookupError('after replacing')


names = ['zzmlf_e']
R['a_replaced_entry_is_removed_too'] = using(
    SourceFinder({'zzmlf_e': replace_then_fail}), names,
    lambda: [attempt('zzmlf_e'), in_modules(*names)])

# The exception that escapes is the body's own, unchanged.
names = ['zzmlf_f']


def own_exception():
    try:
        __import__('zzmlf_f')
    except ValueError as exc:
        return [type(exc).__name__, exc.args]


R['the_bodys_exception_escapes'] = using(
    SourceFinder({'zzmlf_f': 'raise ValueError("from the body", 7)\n'}), names,
    own_exception)


# reload() of something that is not a module.
def reload_error(obj):
    try:
        importlib.reload(obj)
        return 'reloaded'
    except Exception as exc:
        return [type(exc).__name__, str(exc), getattr(exc, 'name', None)]


R['reload_of_a_str'] = reload_error('typing')


# ...whose traceback names no AttributeError: it is raised ``from None''.
def reload_str_context():
    try:
        importlib.reload('typing')
    except TypeError as exc:
        return [exc.__suppress_context__, exc.__cause__]


R['reload_of_a_str_hides_its_context'] = reload_str_context()

# reload() of a module with no spec that no finder finds.
sys.modules['zzmlf_nospec'] = types.ModuleType('zzmlf_nospec')
try:
    R['reload_of_a_specless_module_nothing_finds'] = reload_error(sys.modules['zzmlf_nospec'])
finally:
    sys.modules.pop('zzmlf_nospec', None)

# reload() of a module that sys.modules does not hold.
R['reload_of_a_module_not_in_sys_modules'] = reload_error(types.ModuleType('zzmlf_absent'))

# reload() of a built-in module answers the module.
R['reload_of_a_builtin_module'] = [importlib.reload(sys) is sys]

EXPECTED = {
    'parent_raises_after_importing_child': [
        'ZeroDivisionError', [False, True], 'ZeroDivisionError', [False, True]],
    'parent_raises_after_relative_import': [
        'ZeroDivisionError', [False, True], 'ZeroDivisionError', [False, True]],
    'subpackage_raises_after_double_relative_import': [
        'ZeroDivisionError', [True, False, True]],
    'failed_submodule_is_not_bound_on_its_package': ['KeyError', False, [True, False]],
    'a_replaced_entry_is_removed_too': ['LookupError', [False]],
    'the_bodys_exception_escapes': ['ValueError', ('from the body', 7)],
    'reload_of_a_str': ['TypeError', 'reload() argument must be a module', None],
    'reload_of_a_str_hides_its_context': [True, None],
    'reload_of_a_specless_module_nothing_finds': [
        'ModuleNotFoundError', "spec not found for the module 'zzmlf_nospec'", 'zzmlf_nospec'],
    'reload_of_a_module_not_in_sys_modules': [
        'ImportError', 'module zzmlf_absent not in sys.modules', 'zzmlf_absent'],
    'reload_of_a_builtin_module': [True],
}

RESULTS = {k: (R.get(k, '<missing>') == v) or 'got: %r' % (R.get(k, '<missing>'),)
           for k, v in EXPECTED.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    for k, v in RESULTS.items():
        print(('OK   ' if v is True else 'FAIL ') + k + ('' if v is True else ' ' + v))
    print('%d checks, %d failing' % (len(RESULTS), len(mismatches())))
