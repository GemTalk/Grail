"""importlib.machinery.FileFinder, and a source loader's get_code.

FileFinder is CPython's path entry finder for a directory: PathFinder makes
one for each directory it searches and caches it in
``sys.path_importer_cache``, and ``pkgutil`` reports it as a ModuleInfo's
``module_finder``.  Grail had no such name, so ``isinstance(...,
importlib.machinery.FileFinder)`` raised AttributeError (test_runpy
test_pkgutil_walk_packages).

``get_code(fullname)`` answers a module's code object, compiled from its
source; runpy runs a module by it.  The loader on an imported module had
only get_source, so run_module of a module already imported -- the stdlib's
own runpy, a package's submodule -- raised AttributeError (test_runpy
test_library_module, test_package_imported_no_warning,
test_submodule_imported_warning).

Paths are shown relative to the directory the files were written to, as
ROOT.  Each case runs in its own function, and an exception is recorded as
its type and message.  Every expectation was measured against CPython 3.14.8
with ``--emit``.
"""

import importlib
import importlib.machinery
import importlib.util
import os
import pkgutil
import runpy
import sys
import tempfile
import warnings

RESULTS = {}

ROOT = os.path.realpath(tempfile.mkdtemp())


def write(rel, text=''):
    path = os.path.join(ROOT, *rel.split('/'))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write(text)
    return path


write('ffg_pkg/__init__.py')
write('ffg_pkg/sub.py', 'y = 2\n')
write('ffg_mod.py', 'x = 1\n')
write('ffg_imported.py', 'w = 4\n')
write('ffg_gone.py', 'v = 5\n')
write('ffg_ns/inner.py')
write('ffg_alt.pyx', 'z = 3\n')
sys.path.insert(0, ROOT)


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, str(e).replace(ROOT, 'ROOT'))


def shown(path):
    if not isinstance(path, str):
        return path
    return path.replace(ROOT, 'ROOT')


def finder(*details):
    return importlib.machinery.FileFinder(ROOT, *details)


SOURCE = (importlib.machinery.SourceFileLoader, importlib.machinery.SOURCE_SUFFIXES)


def described(spec):
    if spec is None:
        return None
    locations = spec.submodule_search_locations
    return (spec.name, type(spec.loader).__name__, shown(spec.origin),
            None if locations is None else [shown(p) for p in locations])


def walked():
    infos = list(pkgutil.walk_packages([ROOT]))
    return (sorted((i.name, i.ispkg) for i in infos),
            all(isinstance(i.module_finder, importlib.machinery.FileFinder) for i in infos),
            sorted({shown(i.module_finder.path) for i in infos}))


def paths():
    FileFinder = importlib.machinery.FileFinder
    return (FileFinder('').path == os.getcwd(), FileFinder('.').path == os.getcwd(),
            FileFinder('ffg_rel').path == os.path.abspath('ffg_rel'))


def hook_on_a_file():
    hook = importlib.machinery.FileFinder.path_hook(SOURCE)
    try:
        hook(os.path.join(ROOT, 'ffg_mod.py'))
    except ImportError as e:
        return type(e).__name__, str(e), shown(e.path)
    return 'no error'


def hook_on_a_directory():
    made = importlib.machinery.FileFinder.path_hook(SOURCE)(ROOT)
    return type(made).__name__, shown(made.path), described(made.find_spec('ffg_mod'))


def path_finder_caches():
    sys.path_importer_cache.pop(ROOT, None)
    spec = importlib.machinery.PathFinder.find_spec('ffg_mod', [ROOT])
    return type(sys.path_importer_cache[ROOT]).__name__, described(spec)


def code_of(loader, name):
    code = loader.get_code(name)
    ns = {}
    exec(code, ns)
    return type(code).__name__, shown(code.co_filename), sorted(k for k in ns if k != '__builtins__')


def imported_get_code():
    module = importlib.import_module('ffg_imported')
    return code_of(module.__loader__, 'ffg_imported')


def run_imported_submodule():
    importlib.import_module('ffg_pkg.sub')
    with warnings.catch_warnings(record=True) as caught:
        warnings.simplefilter('always')
        ns = runpy.run_module('ffg_pkg.sub')
    return ns['y'], ns['__name__'], [w.category.__name__ for w in caught]


def missing_source():
    module = importlib.import_module('ffg_gone')
    os.remove(os.path.join(ROOT, 'ffg_gone.py'))
    try:
        module.__loader__.get_code('ffg_gone')
    except OSError as e:
        return type(e).__name__, e.errno, shown(e.filename)
    return 'no error'


CASES = {
    'walk_packages reports FileFinders': walked,
    'repr': lambda: shown(repr(finder())),
    "path is absolute, the cwd for '' and '.'": paths,
    'path_hook refuses a file': hook_on_a_file,
    'path_hook takes a directory': hook_on_a_directory,
    'no loader details: a module is not found': lambda: described(finder().find_spec('ffg_mod')),
    'no loader details: a package is a namespace portion': lambda: described(finder().find_spec('ffg_pkg')),
    'a module': lambda: described(finder(SOURCE).find_spec('ffg_mod')),
    'a package': lambda: described(finder(SOURCE).find_spec('ffg_pkg')),
    'a namespace portion': lambda: described(finder(SOURCE).find_spec('ffg_ns')),
    'nothing': lambda: described(finder(SOURCE).find_spec('ffg_nothing')),
    'a custom suffix': lambda: described(finder((importlib.machinery.SourceFileLoader, ['.pyx'])).find_spec('ffg_alt')),
    'PathFinder caches a FileFinder': path_finder_caches,
    'get_code from a FileFinder spec': lambda: code_of(finder(SOURCE).find_spec('ffg_mod').loader, 'ffg_mod'),
    'get_code from find_spec': lambda: code_of(importlib.util.find_spec('ffg_mod').loader, 'ffg_mod'),
    'get_code of an imported module': imported_get_code,
    'run_module of an imported submodule': run_imported_submodule,
    'get_code of a source that is gone': missing_source,
}

ACTUAL = {name: outcome(fn) for name, fn in CASES.items()}

EXPECTED = {'walk_packages reports FileFinders': ([('ffg_gone', False),
                                                   ('ffg_imported', False),
                                                   ('ffg_mod', False),
                                                   ('ffg_pkg', True),
                                                   ('ffg_pkg.sub', False)],
                                                  True,
                                                  ['ROOT', 'ROOT/ffg_pkg']),
            'repr': "FileFinder('ROOT')",
            "path is absolute, the cwd for '' and '.'": (True, True, True),
            'path_hook refuses a file': ('ImportError', 'only directories are supported', 'ROOT/ffg_mod.py'),
            'path_hook takes a directory': ('FileFinder',
                                            'ROOT',
                                            ('ffg_mod', 'SourceFileLoader', 'ROOT/ffg_mod.py', None)),
            'no loader details: a module is not found': None,
            'no loader details: a package is a namespace portion': ('ffg_pkg',
                                                                    'NoneType',
                                                                    None,
                                                                    ['ROOT/ffg_pkg']),
            'a module': ('ffg_mod', 'SourceFileLoader', 'ROOT/ffg_mod.py', None),
            'a package': ('ffg_pkg', 'SourceFileLoader', 'ROOT/ffg_pkg/__init__.py', ['ROOT/ffg_pkg']),
            'a namespace portion': ('ffg_ns', 'NoneType', None, ['ROOT/ffg_ns']),
            'nothing': None,
            'a custom suffix': ('ffg_alt', 'SourceFileLoader', 'ROOT/ffg_alt.pyx', None),
            'PathFinder caches a FileFinder': ('FileFinder',
                                               ('ffg_mod', 'SourceFileLoader', 'ROOT/ffg_mod.py', None)),
            'get_code from a FileFinder spec': ('code', 'ROOT/ffg_mod.py', ['x']),
            'get_code from find_spec': ('code', 'ROOT/ffg_mod.py', ['x']),
            'get_code of an imported module': ('code', 'ROOT/ffg_imported.py', ['w']),
            'run_module of an imported submodule': (2, 'ffg_pkg.sub', ['RuntimeWarning']),
            'get_code of a source that is gone': ('FileNotFoundError', 2, 'ROOT/ffg_gone.py')}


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
