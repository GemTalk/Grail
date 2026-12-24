"""Fixture: importlib.util.spec_from_loader and spec_from_file_location as CPython's.

CPython's spec_from_loader (Lib/importlib/_bootstrap.py) takes the origin
from the loader's ``_ORIGIN'' when none is given, and hands a loader that
answers ``get_filename'' to spec_from_file_location, which gives the spec a
location, a ``cached'' path and, for a package, the file's directory as its
search location.  Any other spec has no location.  Grail took the origin from
the loader's ``path'', gave every spec a location, and gave a file loader's
package an empty search list (test_importlib's FactoryTests).

spec_from_file_location with no loader gives a source file a
SourceFileLoader for that name and path, as CPython does; Grail gave it its
own ``_Loader'', which has no name.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import importlib.machinery
import importlib.util
import os
import sys
import tempfile


class Loader:
    """CPython's test_spec TestLoader: get_filename only with a path, and
    is_package only when told."""

    def __init__(self, path=None, is_package=None):
        self.path = path
        self.package = is_package

    def __getattr__(self, name):
        if name == 'get_filename' and self.path is not None:
            return self._get_filename
        if name == 'is_package' and self.package is not None:
            return self._is_package
        raise AttributeError(name)

    def _get_filename(self, name):
        return self.path

    def _is_package(self, name):
        return self.package

    def create_module(self, spec):
        return None

    def exec_module(self, module):
        pass


class Origin(Loader):
    _ORIGIN = 'from the loader'


def fields(spec):
    return [spec.name, spec.origin, spec.submodule_search_locations,
            spec.cached, spec.has_location]


R = {}
path = os.path.abspath('zzsf_spam.py')
cached = importlib.util.cache_from_source(path)
here = os.path.dirname(path)

R['plain_loader'] = fields(importlib.util.spec_from_loader('zzsf', Loader()))
R['origin_given'] = fields(importlib.util.spec_from_loader(
    'zzsf', Loader(), origin='somewhere'))
R['origin_given_package'] = fields(importlib.util.spec_from_loader(
    'zzsf', Loader(), origin='somewhere', is_package=True))
R['origin_from_the_loader'] = fields(importlib.util.spec_from_loader(
    'zzsf', Origin()))
R['package_from_the_loader'] = fields(importlib.util.spec_from_loader(
    'zzsf', Loader(is_package=True)))


class Refuses(Loader):
    def is_package(self, name):
        raise ImportError


R['is_package_refused'] = fields(importlib.util.spec_from_loader('zzsf', Refuses()))

file_loader = Loader(path)
spec = importlib.util.spec_from_loader('zzsf', file_loader)
R['file_loader'] = fields(spec) + [spec.loader is file_loader]
R['file_loader_module'] = fields(importlib.util.spec_from_loader(
    'zzsf', file_loader, is_package=False))
R['file_loader_package'] = fields(importlib.util.spec_from_loader(
    'zzsf', file_loader, is_package=True))
R['file_loader_says_package'] = fields(importlib.util.spec_from_loader(
    'zzsf', Loader(path, True)))
# An origin given wins over get_filename: no location.
R['file_loader_with_origin'] = fields(importlib.util.spec_from_loader(
    'zzsf', file_loader, origin='elsewhere'))

spec = importlib.util.spec_from_file_location('zzsf', path)
R['file_location_default_loader'] = [
    type(spec.loader) is importlib.machinery.SourceFileLoader,
    spec.loader.name, spec.loader.path] + fields(spec)
R['file_location_not_source'] = [
    importlib.util.spec_from_file_location('zzsf', 'zzsf_spam.txt'),
    importlib.util.spec_from_file_location('zzsf')]

# The default loader runs the file.
root = tempfile.mkdtemp()
source = os.path.join(root, 'zzsf_run.py')
with open(source, 'w') as f:
    f.write('VALUE = 6 * 7\nNAME = __name__\n')
spec = importlib.util.spec_from_file_location('zzsf_run', source)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
R['file_location_loader_runs_the_file'] = [
    module.VALUE, module.NAME, module.__file__ == source,
    module.__loader__ is spec.loader, spec.loader.get_filename('zzsf_run') == source,
    'zzsf_run' in sys.modules]

EXPECTED = {
    'plain_loader': ['zzsf', None, None, None, False],
    'origin_given': ['zzsf', 'somewhere', None, None, False],
    'origin_given_package': ['zzsf', 'somewhere', [], None, False],
    'origin_from_the_loader': ['zzsf', 'from the loader', None, None, False],
    'package_from_the_loader': ['zzsf', None, [], None, False],
    'is_package_refused': ['zzsf', None, None, None, False],
    'file_loader': ['zzsf', path, None, cached, True, True],
    'file_loader_module': ['zzsf', path, None, cached, True],
    'file_loader_package': ['zzsf', path, [here], cached, True],
    'file_loader_says_package': ['zzsf', path, [here], cached, True],
    'file_loader_with_origin': ['zzsf', 'elsewhere', None, None, False],
    'file_location_default_loader': [
        True, 'zzsf', path, 'zzsf', path, None, cached, True],
    'file_location_not_source': [None, None],
    'file_location_loader_runs_the_file': [42, 'zzsf_run', True, True, True, False],
}

RESULTS = {k: (R.get(k, '<missing>') == v) or 'got: %r' % (R.get(k, '<missing>'),)
           for k, v in EXPECTED.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    for k, v in RESULTS.items():
        print(('OK   ' if v is True else 'FAIL ') + k + ('' if v is True else ' ' + v))
    print('%d checks, %d failing' % (len(RESULTS), len(mismatches())))
