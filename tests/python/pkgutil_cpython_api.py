"""pkgutil is CPython's, and Grail's import machinery answers what it asks.

Grail's pkgutil was its own partial version: iter_modules, walk_packages,
get_importer, get_data, read_code and resolve_name, and none of the rest.
test_pkgutil failed 14 of its 21 tests on it:

* extend_path and iter_importers were missing;
* get_data read the file beside the package's ``__file__`` instead of asking
  the loader, so it could not read a resource inside a zip archive;
* iter_modules and walk_packages listed nothing in a zip archive, and took
  a bytes path as a list of directories.

It is now CPython 3.14.8's, with two changes for Grail.  get_importer makes a
FileFinder for a directory, because Grail's sys.path_hooks has no FileFinder
hook.  iter_importers() with no name walks Grail's search roots, because its
stdlib is not on sys.path.  Each check below drives one of the functions
that were missing or wrong, through the finder, loader or zipimporter Grail
gives it.

Paths are shown relative to the temporary directory the files are written
to, as ROOT.  Every EXPECTED value was produced by running this file under
CPython 3.14 (``--emit``), not written by hand.
"""

import importlib
import os
import pkgutil
import shutil
import sys
import tempfile
import zipfile

EXPECTED = {
    'extend_path joins a portion from each directory': [['ROOT/d1/zz_pkgutil_ext', 'ROOT/d2/zz_pkgutil_ext'], 1, 2],
    "iter_importers of a submodule answers its package's finder": [1, 'FileFinder', True, 'ROOT/d3/zz_pkgutil_imp', 'SourceFileLoader'],
    'get_importer caches the finder it makes for a directory': ['FileFinder', True, True, None],
    "get_data reads a resource through a zip archive's loader": ['zipimporter', b'zipped data\n'],
    'walk_packages lists a zip archive': [('zz_pkgutil_zip', True), ('zz_pkgutil_zip.inner', False), ('zz_pkgutil_zip.sub', True), ('zz_pkgutil_zip.sub.leaf', False)],
    'a str or bytes path is refused': ['ValueError', 'ValueError', 'TypeError'],
}

ROOT = os.path.realpath(tempfile.mkdtemp(prefix='pkgutil_api_'))


def _rel(path):
    return 'ROOT' + path[len(ROOT):] if path.startswith(ROOT) else path


def _write(relative, text=''):
    path = os.path.join(ROOT, relative)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write(text)
    return path


def _forget(prefix):
    for name in [n for n in sys.modules if n == prefix or n.startswith(prefix + '.')]:
        del sys.modules[name]


def check_extend_path_joins_a_portion_from_each_directory():
    init = ('from pkgutil import extend_path\n'
            '__path__ = extend_path(__path__, __name__)\n')
    _write('d1/zz_pkgutil_ext/__init__.py', init)
    _write('d1/zz_pkgutil_ext/a.py', 'X = 1\n')
    _write('d2/zz_pkgutil_ext/__init__.py', init)
    _write('d2/zz_pkgutil_ext/b.py', 'Y = 2\n')
    d1, d2 = os.path.join(ROOT, 'd1'), os.path.join(ROOT, 'd2')
    sys.path.insert(0, d1)
    sys.path.insert(1, d2)
    try:
        import zz_pkgutil_ext.a
        import zz_pkgutil_ext.b
        return [sorted(_rel(p) for p in zz_pkgutil_ext.__path__),
                zz_pkgutil_ext.a.X, zz_pkgutil_ext.b.Y]
    finally:
        sys.path.remove(d1)
        sys.path.remove(d2)
        _forget('zz_pkgutil_ext')


def check_iter_importers_of_a_submodule_answers_its_packages_finder():
    _write('d3/zz_pkgutil_imp/__init__.py')
    _write('d3/zz_pkgutil_imp/mod.py', 'Z = 3\n')
    d3 = os.path.join(ROOT, 'd3')
    sys.path.insert(0, d3)
    try:
        importlib.import_module('zz_pkgutil_imp.mod')
        importers = list(pkgutil.iter_importers('zz_pkgutil_imp.mod'))
        finder = importers[0]
        expected = pkgutil.get_importer(os.path.join(d3, 'zz_pkgutil_imp'))
        spec = finder.find_spec('zz_pkgutil_imp.mod')
        return [len(importers), type(finder).__name__, finder is expected,
                _rel(finder.path), type(spec.loader).__name__]
    finally:
        sys.path.remove(d3)
        _forget('zz_pkgutil_imp')


def check_get_importer_caches_the_finder_it_makes_for_a_directory():
    d4 = os.path.dirname(_write('d4/plain.py', 'W = 4\n'))
    sys.path_importer_cache.pop(d4, None)
    first = pkgutil.get_importer(d4)
    return [type(first).__name__, pkgutil.get_importer(d4) is first,
            sys.path_importer_cache.get(d4) is first,
            pkgutil.get_importer(os.path.join(d4, 'plain.py'))]


def _zip():
    path = os.path.join(ROOT, 'archive.zip')
    if not os.path.exists(path):
        with zipfile.ZipFile(path, 'w') as z:
            z.writestr('zz_pkgutil_zip/__init__.py', '')
            z.writestr('zz_pkgutil_zip/inner.py', 'V = 5\n')
            z.writestr('zz_pkgutil_zip/res.txt', 'zipped data\n')
            z.writestr('zz_pkgutil_zip/sub/__init__.py', '')
            z.writestr('zz_pkgutil_zip/sub/leaf.py', '')
    return path


def check_get_data_reads_a_resource_through_a_zip_archives_loader():
    archive = _zip()
    sys.path.insert(0, archive)
    try:
        import zz_pkgutil_zip
        return [type(zz_pkgutil_zip.__spec__.loader).__name__,
                pkgutil.get_data('zz_pkgutil_zip', 'res.txt')]
    finally:
        sys.path.remove(archive)
        _forget('zz_pkgutil_zip')


def check_walk_packages_lists_a_zip_archive():
    archive = _zip()
    sys.path.insert(0, archive)
    try:
        return sorted((m.name, m.ispkg) for m in pkgutil.walk_packages([archive]))
    finally:
        sys.path.remove(archive)
        _forget('zz_pkgutil_zip')


def check_a_str_or_bytes_path_is_refused():
    out = []
    for call in (lambda: list(pkgutil.iter_modules('abc')),
                 lambda: list(pkgutil.walk_packages('abc')),
                 lambda: list(pkgutil.walk_packages(b'abc'))):
        try:
            call()
            out.append('no error')
        except Exception as e:
            out.append(type(e).__name__)
    return out


def _results():
    checks = {
        'extend_path joins a portion from each directory': check_extend_path_joins_a_portion_from_each_directory,
        "iter_importers of a submodule answers its package's finder": check_iter_importers_of_a_submodule_answers_its_packages_finder,
        'get_importer caches the finder it makes for a directory': check_get_importer_caches_the_finder_it_makes_for_a_directory,
        "get_data reads a resource through a zip archive's loader": check_get_data_reads_a_resource_through_a_zip_archives_loader,
        'walk_packages lists a zip archive': check_walk_packages_lists_a_zip_archive,
        'a str or bytes path is refused': check_a_str_or_bytes_path_is_refused,
    }
    out = {}
    try:
        for name, check in checks.items():
            try:
                out[name] = check()
            except Exception as e:
                out[name] = 'raised %s: %s' % (type(e).__name__, e)
    finally:
        shutil.rmtree(ROOT, ignore_errors=True)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


_EMIT = __name__ == '__main__' and sys.argv[1:] == ['--emit']
RESULTS = None if _EMIT else _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if _EMIT:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
