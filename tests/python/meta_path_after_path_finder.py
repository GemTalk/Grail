"""A finder appended to ``sys.meta_path`` comes after the sys.path search (#3091).

CPython's ``sys.meta_path`` is ``[BuiltinImporter, FrozenImporter,
PathFinder]``, so a finder a caller APPENDS is asked only for a name the
sys.path search did not find, and ``insert(0, f)`` is how a finder asks to go
first.  Grail asked every finder before its native search, whatever its
position, so an appended finder could take over a module that is on sys.path:
test_doctest's TestHook appends one that answers every name and whose
exec_module raises, and its test_lineendings example failed.

Each check prints OK when Grail does what CPython 3.14 does; run this file
under CPython to see the expected output.
"""

import importlib.abc
import importlib.machinery
import importlib.util
import os
import shutil
import sys
import tempfile

ROOT = tempfile.mkdtemp()
PKG = 'zz_meta_after_pkg'
MOD = 'zz_meta_after_mod'
SIX = 'zz_meta_after_six'


def _write(rel, text=''):
    path = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write(text)


_write(os.path.join(PKG, '__init__.py'), 'WHERE = "path"\n')
_write(os.path.join(PKG, 'sub.py'), 'WHERE = "path"\n')
_write(MOD + '.py', 'WHERE = "path"\n')
# six's shape: a module on the path that calls itself a package.
_write(SIX + '.py', '__path__ = []\nWHERE = "path"\n')


class _Loader(importlib.abc.Loader):
    def create_module(self, spec):
        return None

    def exec_module(self, module):
        module.WHERE = 'finder'


class Recorder(importlib.abc.MetaPathFinder):
    """Records every name it is asked for, and supplies a module for the
    names in ``supplies``."""

    def __init__(self, supplies=()):
        self.asked = []
        self.supplies = set(supplies)

    def find_spec(self, fullname, path, target=None):
        self.asked.append(fullname)
        if fullname in self.supplies:
            return importlib.util.spec_from_loader(fullname, _Loader())
        return None


class SixLike(importlib.abc.MetaPathFinder):
    """six's importer, which six APPENDS to sys.meta_path: it fabricates
    ``six.moves`` (a package) and the modules under it."""

    def __init__(self):
        self.asked = []

    def find_spec(self, fullname, path, target=None):
        self.asked.append(fullname)
        if fullname == SIX + '.moves':
            return importlib.util.spec_from_loader(fullname, _Loader(),
                                                   is_package=True)
        if fullname == SIX + '.moves.sub':
            return importlib.util.spec_from_loader(fullname, _Loader())
        return None


class Installed:
    """Puts finders into sys.meta_path (appended, or at an index) and the
    temporary root on sys.path, then puts everything back and forgets the
    modules imported under them."""

    def __init__(self, finder, index=None):
        self.finder = finder
        self.index = index

    def __enter__(self):
        self.saved_meta = list(sys.meta_path)
        self.saved_path = list(sys.path)
        sys.path.insert(0, ROOT)
        sys.path_importer_cache.clear()
        if self.index is None:
            sys.meta_path.append(self.finder)
        else:
            sys.meta_path.insert(self.index, self.finder)
        return self.finder

    def __exit__(self, *exc):
        sys.meta_path[:] = self.saved_meta
        sys.path[:] = self.saved_path
        sys.path_importer_cache.clear()
        for name in list(sys.modules):
            if name.startswith('zz_meta_after'):
                del sys.modules[name]
        return False


def the_default_list_ends_with_path_finder():
    return sys.meta_path[-1] is importlib.machinery.PathFinder


def an_appended_finder_is_not_asked_for_a_module_on_the_path():
    with Installed(Recorder()) as f:
        mod = __import__(MOD)
        return mod.WHERE == 'path' and MOD not in f.asked


def an_appended_finder_is_not_asked_for_a_package_or_its_submodule():
    with Installed(Recorder()) as f:
        __import__(PKG + '.sub')
        sub = sys.modules[PKG + '.sub']
        return (sub.WHERE == 'path' and PKG not in f.asked
                and PKG + '.sub' not in f.asked)


def an_appended_finder_that_claims_a_path_module_loses_to_the_path():
    with Installed(Recorder(supplies=[MOD])):
        return __import__(MOD).WHERE == 'path'


def an_appended_finder_is_asked_for_what_the_path_misses():
    with Installed(Recorder(supplies=['zz_meta_after_missing'])) as f:
        mod = __import__('zz_meta_after_missing')
        return mod.WHERE == 'finder' and f.asked == ['zz_meta_after_missing']


def an_appended_finder_supplies_a_missing_submodule():
    with Installed(Recorder(supplies=[PKG + '.extra'])) as f:
        __import__(PKG + '.extra')
        return (sys.modules[PKG + '.extra'].WHERE == 'finder'
                and f.asked == [PKG + '.extra'])


def a_from_import_asks_it_for_a_missing_submodule():
    with Installed(Recorder(supplies=[PKG + '.other'])) as f:
        ns = {}
        exec('from %s import other' % PKG, ns)
        return ns['other'].WHERE == 'finder' and f.asked == [PKG + '.other']


def a_six_like_appended_importer_fabricates_a_package_and_its_child():
    with Installed(SixLike()) as f:
        __import__(SIX + '.moves.sub')
        ns = {}
        exec('from %s.moves import sub' % SIX, ns)
        return (sys.modules[SIX].WHERE == 'path'
                and sys.modules[SIX + '.moves.sub'].WHERE == 'finder'
                and ns['sub'] is sys.modules[SIX + '.moves.sub']
                and f.asked == [SIX + '.moves', SIX + '.moves.sub'])


def a_finder_still_missing_raises_module_not_found():
    with Installed(Recorder()) as f:
        try:
            __import__('zz_meta_after_nowhere')
        except ModuleNotFoundError as e:
            return e.name == 'zz_meta_after_nowhere' and f.asked == ['zz_meta_after_nowhere']
        return False


def a_finder_inserted_first_wins_over_the_path():
    with Installed(Recorder(supplies=[MOD]), index=0) as f:
        return __import__(MOD).WHERE == 'finder' and f.asked == [MOD]


def a_finder_inserted_before_path_finder_wins_over_the_path():
    index = sys.meta_path.index(importlib.machinery.PathFinder)
    with Installed(Recorder(supplies=[MOD]), index=index) as f:
        return __import__(MOD).WHERE == 'finder' and f.asked == [MOD]


CHECKS = [
    the_default_list_ends_with_path_finder,
    an_appended_finder_is_not_asked_for_a_module_on_the_path,
    an_appended_finder_is_not_asked_for_a_package_or_its_submodule,
    an_appended_finder_that_claims_a_path_module_loses_to_the_path,
    an_appended_finder_is_asked_for_what_the_path_misses,
    an_appended_finder_supplies_a_missing_submodule,
    a_from_import_asks_it_for_a_missing_submodule,
    a_six_like_appended_importer_fabricates_a_package_and_its_child,
    a_finder_still_missing_raises_module_not_found,
    a_finder_inserted_first_wins_over_the_path,
    a_finder_inserted_before_path_finder_wins_over_the_path,
]


def outcome(fn):
    try:
        got = fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)
    return True if got is True else 'answered %r' % (got,)


# Filled as the module is imported; CPythonFixtureTestCase reads it.
RESULTS = {}
try:
    for _fn in CHECKS:
        RESULTS[_fn.__name__] = outcome(_fn)
finally:
    shutil.rmtree(ROOT, ignore_errors=True)


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for _name, _got in RESULTS.items():
        if _got is True:
            print('OK  ', _name)
        else:
            print('FAIL', _name, _got)
