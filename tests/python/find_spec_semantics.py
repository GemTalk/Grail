"""Fixture: importlib.util.find_spec as CPython's.

CPython's find_spec (Lib/importlib/util.py) resolves a relative name against
``package`` first, raising ImportError when there is no package, and then
asks ``_bootstrap._find_spec``, which walks sys.meta_path in order.  A file's
loader compares equal to another for the same file (FileLoader.__eq__), so
two finds of one module answer equal specs.  Grail ignored ``package``, so
``find_spec('.ham', 'spam')`` answered None; never asked sys.meta_path, so a
finder put there was ignored; and gave each find a loader equal only to
itself (test_importlib's FindSpecTests and FindLoaderPEP451Tests).

The import system asks Grail's pinned GrailBuiltinImporter first wherever it
sits (tests/python/meta_path_finders.py), so a finder cannot take one of
Grail's own modules; find_spec follows the same rule.  That one is GRAIL-ONLY
and prints XFAIL under CPython, where a finder at meta_path[0] is asked first.

Every other check holds under CPython 3.14, which is what makes it evidence.
"""

import importlib.machinery
import importlib.util
import os
import sys
import tempfile


class Answers:
    """A meta-path finder that answers every name it is asked for."""

    def __init__(self):
        self.asked = []

    def find_spec(self, name, path=None, target=None):
        self.asked.append(name)
        return importlib.machinery.ModuleSpec(name, ('loader of', name, path))


def with_meta_path(meta_path, body):
    saved = sys.meta_path[:]
    sys.meta_path[:] = meta_path
    try:
        return body()
    finally:
        sys.meta_path[:] = saved


def raised(body):
    try:
        body()
        return None
    except Exception as exc:
        return type(exc).__name__


R = {}
root = tempfile.mkdtemp()
pkg = os.path.join(root, 'zzfss_pkg')
os.mkdir(pkg)
with open(os.path.join(pkg, '__init__.py'), 'w') as f:
    f.write('')
with open(os.path.join(pkg, 'ham.py'), 'w') as f:
    f.write('X = 1\n')
importlib.invalidate_caches()
sys.path.insert(0, root)
try:
    # A relative name is resolved against the package, which is imported to
    # read its __path__; the submodule is not.
    spec = importlib.util.find_spec('.ham', 'zzfss_pkg')
    R['relative_name_resolves_against_package'] = [
        spec is not None and spec.name, 'zzfss_pkg' in sys.modules,
        'zzfss_pkg.ham' in sys.modules]
    sys.modules.pop('zzfss_pkg', None)

    # Two levels up from a subpackage name.
    spec = importlib.util.find_spec('..ham', 'zzfss_pkg.sub')
    R['two_dots_go_up_two_levels'] = [spec is not None and spec.name]
    sys.modules.pop('zzfss_pkg', None)

    # A relative name with no package is an ImportError, raised before
    # anything is imported.
    R['relative_name_without_package'] = [
        raised(lambda: importlib.util.find_spec('.ham')),
        raised(lambda: importlib.util.find_spec('.ham', '')),
        'zzfss_pkg' in sys.modules]

    # Two finds of one file answer equal specs: their loaders compare equal,
    # and hash alike, as FileLoader's do.
    first = importlib.util.find_spec('zzfss_pkg.ham')
    second = importlib.util.find_spec('zzfss_pkg.ham')
    R['two_finds_answer_equal_specs'] = [
        first == second, first.loader is second.loader,
        first.loader == second.loader,
        hash(first.loader) == hash(second.loader)]
    sys.modules.pop('zzfss_pkg', None)

    # A loader for another file is not equal.
    other = importlib.util.find_spec('zzfss_pkg')
    R['loaders_of_two_files_differ'] = [
        other.loader == first.loader, other == first]
    sys.modules.pop('zzfss_pkg', None)
finally:
    sys.path.remove(root)

# A finder on sys.meta_path answers, whatever it answers.
finder = Answers()
R['a_finder_on_meta_path_answers'] = with_meta_path(
    [finder], lambda: [importlib.util.find_spec('zzfss_mod').loader, finder.asked])

# The package argument of an absolute name is ignored; the finder is asked
# with no path for a top-level name.
finder = Answers()
R['package_of_an_absolute_name_is_ignored'] = with_meta_path(
    [finder], lambda: [importlib.util.find_spec('zzfss_mod', 'elsewhere').loader])

# A finder that declines leaves the module to the next, and nothing at all is
# None.
class Declines:
    def find_spec(self, name, path=None, target=None):
        return None


R['nothing_finds_it'] = with_meta_path(
    [Declines()] + sys.meta_path,
    lambda: [importlib.util.find_spec('zzfss_never_going_to_find_this')])

# A module sys.modules holds answers its own spec without asking a finder.
finder = Answers()
R['a_loaded_module_answers_its_spec'] = with_meta_path(
    [finder] + sys.meta_path,
    lambda: [importlib.util.find_spec('os') is sys.modules['os'].__spec__,
             finder.asked])


def grail_stdlib_module_is_not_taken_by_a_finder():
    """A finder at meta_path[0] does not take a module Grail ships."""
    sys.modules.pop('tabnanny', None)
    finder = Answers()
    spec = with_meta_path([finder] + sys.meta_path,
                          lambda: importlib.util.find_spec('tabnanny'))
    return isinstance(spec.origin, str) and spec.origin.endswith('tabnanny.py')


GRAIL_ONLY = [grail_stdlib_module_is_not_taken_by_a_finder]

EXPECTED = {
    'relative_name_resolves_against_package': ['zzfss_pkg.ham', True, False],
    'two_dots_go_up_two_levels': ['zzfss_pkg.ham'],
    'relative_name_without_package': ['ImportError', 'ImportError', False],
    'two_finds_answer_equal_specs': [True, False, True, True],
    'loaders_of_two_files_differ': [False, False],
    'a_finder_on_meta_path_answers': [('loader of', 'zzfss_mod', None), ['zzfss_mod']],
    'package_of_an_absolute_name_is_ignored': [('loader of', 'zzfss_mod', None)],
    'nothing_finds_it': [None],
    'a_loaded_module_answers_its_spec': [True, []],
}

RESULTS = {k: (R.get(k, '<missing>') == v) or 'got: %r' % (R.get(k, '<missing>'),)
           for k, v in EXPECTED.items()}
if sys.implementation.name == 'grail':
    for _fn in GRAIL_ONLY:
        try:
            RESULTS[_fn.__name__] = _fn() is True or 'got: False'
        except Exception as _exc:
            RESULTS[_fn.__name__] = 'raised: %s: %s' % (type(_exc).__name__, _exc)


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    for k, v in RESULTS.items():
        print(('OK   ' if v is True else 'FAIL ') + k + ('' if v is True else ' ' + v))
    if sys.implementation.name != 'grail':
        # CPython is EXPECTED to disagree with these; XFAIL is that expected
        # disagreement.  XPASS means the difference no longer exists.
        for _fn in GRAIL_ONLY:
            try:
                _v = _fn() is True
            except Exception:
                _v = False
            print('%-5s %s' % ('XPASS' if _v else 'XFAIL', _fn.__name__))
    print('%d checks, %d failing' % (len(RESULTS), len(mismatches())))
