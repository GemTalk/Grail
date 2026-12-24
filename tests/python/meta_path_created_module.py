"""Fixture: the module a meta-path loader's create_module makes gets the
spec's attributes.

CPython's module_from_spec (Lib/importlib/_bootstrap.py) runs
_init_module_attrs on whatever create_module answered: __spec__ always, and
__name__, __loader__, __package__, __path__, __file__ and __cached__ where the
module has none.  Grail set nothing on such a module, so it had no __spec__
unless its loader set one, and a module whose __package__ was deleted kept
none (test_importlib's Setting__package__).

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import importlib.abc
import importlib.machinery
import importlib.util
import sys
import types


class Creates(importlib.abc.MetaPathFinder, importlib.abc.Loader):
    """Answers the names in ``made'' with the module object given there, and
    ``files'' with a spec that has a location."""

    def __init__(self, made, packages=(), files=()):
        self.made = made
        self.packages = set(packages)
        self.files = set(files)

    def find_spec(self, name, path=None, target=None):
        if name not in self.made:
            return None
        if name in self.files:
            return importlib.util.spec_from_file_location(
                name, '/nowhere/%s.py' % name, loader=self,
                submodule_search_locations=[] if name in self.packages else None)
        return importlib.machinery.ModuleSpec(
            name, self, is_package=name in self.packages)

    def create_module(self, spec):
        return self.made[spec.name]

    def exec_module(self, module):
        pass


def using(finder, body):
    sys.meta_path.insert(0, finder)
    try:
        return body()
    except Exception as exc:
        return 'raised %s: %s' % (type(exc).__name__, exc)
    finally:
        sys.meta_path.remove(finder)
        for name in finder.made:
            sys.modules.pop(name, None)


def bare(name):
    """A module with no __package__, __loader__ or __spec__ of its own."""
    module = types.ModuleType(name)
    for attr in ('__package__', '__loader__', '__spec__'):
        try:
            delattr(module, attr)
        except AttributeError:
            pass
    return module


R = {}

# A top-level module gets __package__ '' and its spec.
top = bare('zzcm_top')
finder = Creates({'zzcm_top': top})


def top_level():
    module = importlib.import_module('zzcm_top')
    return [module is top, module.__package__, module.__spec__.name,
            module.__spec__.loader is finder, module.__loader__ is finder]


R['top_level_module'] = using(finder, top_level)

# A package gets its own name as __package__, and a submodule its package's.
pkg, sub = bare('zzcm_pkg'), bare('zzcm_pkg.mod')
finder = Creates({'zzcm_pkg': pkg, 'zzcm_pkg.mod': sub}, packages=['zzcm_pkg'])


def package_and_submodule():
    importlib.import_module('zzcm_pkg.mod')
    return [pkg.__package__, sub.__package__, pkg.__path__, sub.__spec__.parent]


R['package_and_submodule'] = using(finder, package_and_submodule)

# What the module already has is kept, except __spec__.
kept = types.ModuleType('zzcm_kept')
kept.__package__ = 'its own'
kept.__loader__ = 'its loader'
kept.__file__ = 'its file'
kept.__spec__ = 'its spec'
finder = Creates({'zzcm_kept': kept}, files=['zzcm_kept'])


def kept_attributes():
    importlib.import_module('zzcm_kept')
    return [kept.__package__, kept.__loader__, kept.__file__,
            kept.__spec__.name]


R['what_the_module_has_is_kept'] = using(finder, kept_attributes)

# A spec with a location gives a module without one its __file__.
located = bare('zzcm_located')
finder = Creates({'zzcm_located': located}, files=['zzcm_located'])


def located_file():
    importlib.import_module('zzcm_located')
    return [located.__file__, located.__spec__.has_location]


R['a_location_gives_file'] = using(finder, located_file)

# A spec without one does not.
plain = bare('zzcm_plain')
finder = Creates({'zzcm_plain': plain})


def plain_file():
    importlib.import_module('zzcm_plain')
    return [hasattr(plain, '__file__'), plain.__spec__.has_location]


R['no_location_no_file'] = using(finder, plain_file)

EXPECTED = {
    'top_level_module': [True, '', 'zzcm_top', True, True],
    'package_and_submodule': ['zzcm_pkg', 'zzcm_pkg', [], 'zzcm_pkg'],
    'what_the_module_has_is_kept': ['its own', 'its loader', 'its file', 'zzcm_kept'],
    'a_location_gives_file': ['/nowhere/zzcm_located.py', True],
    'no_location_no_file': [False, False],
}

RESULTS = {k: (R.get(k, '<missing>') == v) or 'got: %r' % (R.get(k, '<missing>'),)
           for k, v in EXPECTED.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    for k, v in RESULTS.items():
        print(('OK   ' if v is True else 'FAIL ') + k + ('' if v is True else ' ' + v))
    print('%d checks, %d failing' % (len(RESULTS), len(mismatches())))
