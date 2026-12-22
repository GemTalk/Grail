"""Modules import from a zip file on ``sys.path``, through ``sys.path_hooks``.

CPython puts ``zipimport.zipimporter`` first in ``sys.path_hooks``, and its
path-based finder offers each ``sys.path`` entry to those hooks; the finder a
hook answers is cached in ``sys.path_importer_cache``.  A zip archive on
``sys.path`` (or on a package's ``__path__``) is therefore a place modules,
packages and namespace portions are found, and ``runpy.run_path`` runs one
whose top level holds a ``__main__.py``.

Grail used to have a 13-line ``zipimport`` stub and no hooks: a zip on
``sys.path`` was never searched.  Its ``zipimport`` is now CPython's, its
``sys.path_hooks`` starts with ``zipimporter``, and its import system offers
each entry it cannot search as a directory to the hooks.
``importlib.machinery.PathFinder`` used to search directories only; it now
takes each entry's finder from ``sys.path_importer_cache`` or the hooks, as
CPython's does, with a directory no hook takes searched as FileFinder would
(Grail's ``sys.path_hooks`` has no FileFinder hook).  Grail compiles
source, so a zip that holds only bytecode is not importable (CPython would
load the ``.pyc``); every case here uses source.

Paths are compared relative to the directory the archive was written to.  Each
case runs in its own function, and an exception is recorded as its type and
message.  Every expectation was measured against CPython 3.14.8 with
``--emit``.
"""

import importlib
import importlib.machinery
import importlib.util
import inspect
import os
import pkgutil
import runpy
import sys
import tempfile
import types
import zipfile
import zipimport

RESULTS = {}

ROOT = os.path.realpath(tempfile.mkdtemp())
ZIP = os.path.join(ROOT, 'zimp_lib.zip')
MAIN_ZIP = os.path.join(ROOT, 'zimp_main.zip')
DIRS = os.path.join(ROOT, 'dirs')

with zipfile.ZipFile(ZIP, 'w', compression=zipfile.ZIP_DEFLATED) as _f:
    _f.writestr('zimp_mod.py', 'X = 42\ndef foo():\n    return X\n')
    _f.writestr('zimp_pkg/__init__.py', 'def foo():\n    return "pkg"\n')
    _f.writestr('zimp_pkg/sub.py', 'Y = 7\n')
    _f.writestr('zimp_ns/inner.py', 'Z = 3\n')
    _f.writestr('zimp_direct.py', 'W = 5\n')
    _f.writestr('zimp_ns2/a.py', '')
    _f.writestr('zimp_modwins.py', 'WHERE = "zip"\n')

with zipfile.ZipFile(MAIN_ZIP, 'w') as _f:
    _f.writestr('__main__.py', 'result = (__name__, __file__)\n')

os.makedirs(os.path.join(DIRS, 'zimp_dirns'))
with open(os.path.join(DIRS, 'zimp_dirns', 'inner.py'), 'w') as _f:
    _f.write('')
os.makedirs(os.path.join(DIRS, 'zimp_ns'))
with open(os.path.join(DIRS, 'zimp_ns', 'other.py'), 'w') as _f:
    _f.write('V = 9\n')
for _name in ('zimp_ns2', 'zimp_modwins'):
    os.makedirs(os.path.join(DIRS, _name))
    with open(os.path.join(DIRS, _name, 'b.py'), 'w') as _f:
        _f.write('')
os.makedirs(os.path.join(DIRS, 'zimp_both'))
with open(os.path.join(DIRS, 'zimp_both.py'), 'w') as _f:
    _f.write('')

sys.path.insert(0, DIRS)
sys.path.insert(0, ZIP)


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, shown(str(e)))


def shown(value):
    if isinstance(value, str):
        return value.replace(ROOT, 'ROOT').replace(os.sep, '/')
    if isinstance(value, (list, tuple)):
        return type(value)(shown(v) for v in value)
    return value


def module_named(name):
    __import__(name)
    return sys.modules[name]


def the_first_hook():
    return sys.path_hooks[0] is zipimport.zipimporter


def a_module():
    m = module_named('zimp_mod')
    return (m.X, m.foo(), shown(m.__file__), type(m.__loader__).__name__,
            shown(m.__spec__.origin))


def a_package():
    m = module_named('zimp_pkg')
    return shown(m.__file__), shown(list(m.__path__)), m.foo()


def a_submodule():
    m = module_named('zimp_pkg.sub')
    return m.Y, shown(m.__file__), type(m.__loader__).__name__


def from_import():
    from zimp_pkg import sub
    return sub is sys.modules['zimp_pkg.sub']


def a_namespace_portion():
    m = module_named('zimp_ns.inner')
    other = module_named('zimp_ns.other')
    return m.Z, other.V, shown(list(sys.modules['zimp_ns'].__path__))


def get_source():
    return inspect.getsource(module_named('zimp_pkg').foo)


def the_importer_cache():
    module_named('zimp_mod')
    return type(sys.path_importer_cache.get(ZIP)).__name__


def find_spec_of_a_new_module():
    spec = importlib.util.find_spec('zimp_direct')
    return shown(spec.origin), type(spec.loader).__name__, spec.submodule_search_locations


def import_module():
    return importlib.import_module('zimp_direct').W


def a_missing_module():
    try:
        __import__('zimp_missing')
    except ModuleNotFoundError as e:
        return 'ModuleNotFoundError', str(e), e.name


def run_path():
    # run_path on an archive looks up sys.modules['__main__'], which CPython
    # always has and a Grail session not started from a script does not
    # (#2958).  One is lent for the call where it is missing.
    lent = '__main__' not in sys.modules
    if lent:
        sys.modules['__main__'] = types.ModuleType('__main__')
    try:
        g = runpy.run_path(MAIN_ZIP)
    finally:
        if lent:
            del sys.modules['__main__']
    return shown(g['result']), shown(g['__file__']), type(g['__loader__']).__name__


def cached_in_an_archive():
    m = module_named('zimp_mod')
    p = module_named('zimp_pkg')
    tag = sys.implementation.cache_tag
    return (shown(m.__cached__).replace(tag, 'TAG'), m.__cached__ == m.__spec__.cached,
            shown(p.__cached__).replace(tag, 'TAG'))


def get_importer():
    return (type(pkgutil.get_importer(ZIP)).__name__,
            pkgutil.get_importer(os.path.join(DIRS, 'zimp_both.py')))


def the_importer_itself():
    zi = zipimport.zipimporter(ZIP)
    spec = zi.find_spec('zimp_pkg')
    return (shown(spec.origin), shown(spec.submodule_search_locations),
            zi.is_package('zimp_pkg'), zi.is_package('zimp_mod'),
            zi.get_source('zimp_mod'), zi.find_spec('nope'),
            shown(zi.get_filename('zimp_mod')))


def an_importer_on_a_subdirectory():
    zi = zipimport.zipimporter(os.path.join(ZIP, 'zimp_pkg'))
    return shown(zi.archive), zi.prefix, shown(zi.find_spec('zimp_pkg.sub').origin)


def not_a_zip():
    return outcome(lambda: zipimport.zipimporter(DIRS))


def namespace_find_spec():
    spec = importlib.util.find_spec('zimp_dirns')
    return spec.loader, spec.origin, shown(list(spec.submodule_search_locations))


def a_module_beats_a_directory():
    return shown(importlib.util.find_spec('zimp_both').origin)


def find_spec_of_a_split_namespace():
    spec = importlib.util.find_spec('zimp_ns2')
    return spec.loader, spec.origin, shown(list(spec.submodule_search_locations))


def a_zip_module_beats_a_namespace_directory():
    m = module_named('zimp_modwins')
    return m.WHERE, shown(m.__file__), hasattr(m, '__path__')


def find_spec_of_nothing():
    return importlib.util.find_spec('zimp_no_such_module')


def path_finder_on_a_zip():
    spec = importlib.machinery.PathFinder.find_spec('zimp_pkg', [ZIP])
    return (shown(spec.origin), type(spec.loader).__name__,
            type(sys.path_importer_cache[ZIP]).__name__)


def path_finder_on_a_directory():
    spec = importlib.machinery.PathFinder.find_spec('zimp_both', [DIRS])
    return shown(spec.origin), spec.submodule_search_locations


def path_finder_namespace():
    spec = importlib.machinery.PathFinder.find_spec('zimp_ns', [DIRS, ZIP])
    return spec.origin, shown(list(spec.submodule_search_locations))


class _Finder:
    def __init__(self, entry):
        if entry != 'zimp-entry':
            raise ImportError
        self.entry = entry

    def find_spec(self, fullname, target=None):
        if fullname == 'zimp_hooked':
            return importlib.util.spec_from_loader(fullname, self)
        return None


def path_finder_asks_the_hooks():
    saved = sys.path_hooks[:]
    sys.path_hooks.insert(0, _Finder)
    try:
        spec = importlib.machinery.PathFinder.find_spec('zimp_hooked', ['zimp-entry'])
        missing = importlib.machinery.PathFinder.find_spec('zimp_other', ['zimp-entry'])
        cached = sys.path_importer_cache['zimp-entry']
        return spec.name, spec.loader is cached, type(cached).__name__, missing
    finally:
        sys.path_hooks[:] = saved


def path_finder_invalidate_caches():
    sys.path_importer_cache['zimp-relative'] = None
    importlib.machinery.PathFinder.invalidate_caches()
    return 'zimp-relative' in sys.path_importer_cache, 'zimp-entry' in sys.path_importer_cache, ZIP in sys.path_importer_cache


CASES = {
    'zipimporter is the first path hook': the_first_hook,
    'a module': a_module,
    'a package': a_package,
    'a submodule': a_submodule,
    'from-import of a submodule': from_import,
    'a namespace package across a zip and a directory': a_namespace_portion,
    'inspect.getsource': get_source,
    'sys.path_importer_cache': the_importer_cache,
    'find_spec of a module not yet imported': find_spec_of_a_new_module,
    'import_module': import_module,
    'a missing module': a_missing_module,
    'runpy.run_path on a zip': run_path,
    '__cached__ of a module in a zip': cached_in_an_archive,
    'pkgutil.get_importer': get_importer,
    'zipimporter itself': the_importer_itself,
    'zipimporter on a subdirectory': an_importer_on_a_subdirectory,
    'zipimporter on a directory': not_a_zip,
    'find_spec of a namespace package': namespace_find_spec,
    'find_spec prefers a module to a directory': a_module_beats_a_directory,
    'find_spec of a namespace package across a zip and a directory': find_spec_of_a_split_namespace,
    'a module in a zip beats a namespace directory': a_zip_module_beats_a_namespace_directory,
    'find_spec of a missing module': find_spec_of_nothing,
    'PathFinder on a zip': path_finder_on_a_zip,
    'PathFinder on a directory': path_finder_on_a_directory,
    'PathFinder, a namespace package across a directory and a zip': path_finder_namespace,
    'PathFinder asks sys.path_hooks and caches the finder': path_finder_asks_the_hooks,
    'PathFinder.invalidate_caches': path_finder_invalidate_caches,
}

ACTUAL = {name: outcome(fn) for name, fn in CASES.items()}

EXPECTED = {'zipimporter is the first path hook': True,
            'a module': (42,
                         42,
                         'ROOT/zimp_lib.zip/zimp_mod.py',
                         'zipimporter',
                         'ROOT/zimp_lib.zip/zimp_mod.py'),
            'a package': ('ROOT/zimp_lib.zip/zimp_pkg/__init__.py', ['ROOT/zimp_lib.zip/zimp_pkg'], 'pkg'),
            'a submodule': (7, 'ROOT/zimp_lib.zip/zimp_pkg/sub.py', 'zipimporter'),
            'from-import of a submodule': True,
            'a namespace package across a zip and a directory': (3,
                                                                 9,
                                                                 ['ROOT/zimp_lib.zip/zimp_ns',
                                                                  'ROOT/dirs/zimp_ns']),
            'inspect.getsource': 'def foo():\n    return "pkg"\n',
            'sys.path_importer_cache': 'zipimporter',
            'find_spec of a module not yet imported': ('ROOT/zimp_lib.zip/zimp_direct.py',
                                                       'zipimporter',
                                                       None),
            'import_module': 5,
            'a missing module': ('ModuleNotFoundError', "No module named 'zimp_missing'", 'zimp_missing'),
            'runpy.run_path on a zip': (('<run_path>', 'ROOT/zimp_main.zip/__main__.py'),
                                        'ROOT/zimp_main.zip/__main__.py',
                                        'zipimporter'),
            '__cached__ of a module in a zip': ('ROOT/zimp_lib.zip/__pycache__/zimp_mod.TAG.pyc',
                                                True,
                                                'ROOT/zimp_lib.zip/zimp_pkg/__pycache__/__init__.TAG.pyc'),
            'pkgutil.get_importer': ('zipimporter', None),
            'zipimporter itself': ('ROOT/zimp_lib.zip/zimp_pkg/__init__.py',
                                   ['ROOT/zimp_lib.zip/zimp_pkg'],
                                   True,
                                   False,
                                   'X = 42\ndef foo():\n    return X\n',
                                   None,
                                   'ROOT/zimp_lib.zip/zimp_mod.py'),
            'zipimporter on a subdirectory': ('ROOT/zimp_lib.zip',
                                              'zimp_pkg/',
                                              'ROOT/zimp_lib.zip/zimp_pkg/sub.py'),
            'zipimporter on a directory': 'ZipImportError: not a Zip file',
            'find_spec of a namespace package': (None, None, ['ROOT/dirs/zimp_dirns']),
            'find_spec prefers a module to a directory': 'ROOT/dirs/zimp_both.py',
            'find_spec of a namespace package across a zip and a directory': (None,
                                                                              None,
                                                                              ['ROOT/zimp_lib.zip/zimp_ns2',
                                                                               'ROOT/dirs/zimp_ns2']),
            'a module in a zip beats a namespace directory': ('zip',
                                                              'ROOT/zimp_lib.zip/zimp_modwins.py',
                                                              False),
            'find_spec of a missing module': None,
            'PathFinder on a zip': ('ROOT/zimp_lib.zip/zimp_pkg/__init__.py', 'zipimporter', 'zipimporter'),
            'PathFinder on a directory': ('ROOT/dirs/zimp_both.py', None),
            'PathFinder, a namespace package across a directory and a zip': (None,
                                                                             ['ROOT/dirs/zimp_ns',
                                                                              'ROOT/zimp_lib.zip/zimp_ns']),
            'PathFinder asks sys.path_hooks and caches the finder': ('zimp_hooked', True, '_Finder', None),
            'PathFinder.invalidate_caches': (False, False, True)}


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


for _name, _got in ACTUAL.items():
    _want = EXPECTED.get(_name, '<no expectation>')
    RESULTS[_name] = (_got == _want) or ('got: ' + repr(_got)[:200] + ' want: ' + repr(_want)[:200])


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        pprint.pprint(ACTUAL, width=100, sort_dicts=False)
    else:
        for name, got in RESULTS.items():
            if got is True:
                print('OK', name)
            else:
                print('FAIL', name, got)
