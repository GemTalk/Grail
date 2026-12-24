"""importlib.abc's loaders carry CPython's concrete defaults.

A loader written against them only has to supply what each ABC leaves
abstract: ``exec_module`` for Loader, ``get_code`` or ``get_source`` for
InspectLoader, ``get_data`` and ``get_filename`` for SourceLoader.  The rest
is CPython's, from its ``_abc.Loader`` and ``_bootstrap_external``'s
``_LoaderBasics`` and ``SourceLoader``:

* ``Loader.load_module`` runs ``exec_module`` through
  ``_bootstrap._load_module_shim``; Grail's raised ImportError
  ("load_module() is not supported by Grail").
* InspectLoader has ``exec_module`` and ``load_module``, so the import system
  can load from ``get_code`` alone.
* SourceLoader decodes source as PEP 263 says (a coding cookie, universal
  newlines) and turns an OSError from ``get_data`` into ImportError; Grail
  decoded UTF-8 and let the OSError through.  ``is_package`` reads the file
  name, and a module can be imported through one.
* ``SourceLoader.path_mtime`` is deprecated, and the two stat defaults each
  answer through the other only when that one is overridden.

These are test_importlib's test_abc rows (LoaderLoadModuleTests,
InspectLoaderLoadModuleTests, SourceLoaderGetSourceTests,
SourceOnlyLoaderTests, SourceLoaderDeprecationWarningsTests).

Each check builds its own loaders and cleans up the modules it registers.
Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib.abc
import importlib.util
import sys
import warnings


def _quiet(fn, *args):
    with warnings.catch_warnings():
        warnings.simplefilter('ignore', DeprecationWarning)
        return fn(*args)


class _ExecLoader(importlib.abc.Loader):
    def __init__(self):
        self.found = None

    def exec_module(self, module):
        self.found = module

    def is_package(self, fullname):
        return True


def loader_load_module_fresh():
    name = 'grail_abc_fresh'
    loader = _ExecLoader()
    sys.modules.pop(name, None)
    try:
        returned = _quiet(loader.load_module, name)
        module = loader.found
        return [returned is module, sys.modules.get(name) is module,
                module.__loader__ is loader, module.__spec__.loader is loader,
                module.__name__, module.__spec__.name,
                module.__path__ is not None]
    finally:
        sys.modules.pop(name, None)


def loader_load_module_reload():
    import types
    name = 'grail_abc_reload'
    loader = _ExecLoader()
    module = types.ModuleType(name)
    module.__spec__ = importlib.util.spec_from_loader(name, loader)
    module.__loader__ = loader
    sys.modules[name] = module
    try:
        _quiet(loader.load_module, name)
        return [loader.found is module, sys.modules.get(name) is module]
    finally:
        sys.modules.pop(name, None)


def loader_without_exec_module():
    class Bare(importlib.abc.Loader):
        pass
    try:
        _quiet(Bare().load_module, 'grail_abc_bare')
    except ImportError:
        return 'ImportError'
    return 'no error'


class _CodeLoader(importlib.abc.InspectLoader):
    def __init__(self, code):
        self.code = code

    def get_code(self, fullname):
        return self.code

    def get_source(self, fullname):
        return None

    def is_package(self, fullname):
        return False


def inspect_loader_exec_module():
    loader = _CodeLoader(compile('attr = 42', '<string>', 'exec'))
    spec = importlib.util.spec_from_loader('grail_abc_inspect', loader)
    module = importlib.util.module_from_spec(spec)
    loader.exec_module(module)
    return module.attr


def inspect_loader_load_module():
    name = 'grail_abc_inspect_load'
    loader = _CodeLoader(compile('attr = 7', '<string>', 'exec'))
    sys.modules.pop(name, None)
    try:
        module = _quiet(loader.load_module, name)
        return [module.attr, sys.modules.get(name) is module]
    finally:
        sys.modules.pop(name, None)


def inspect_loader_get_code_none():
    loader = _CodeLoader(None)
    spec = importlib.util.spec_from_loader('grail_abc_none', loader)
    module = importlib.util.module_from_spec(spec)
    try:
        loader.exec_module(module)
    except ImportError:
        return 'ImportError'
    return 'no error'


class _DataLoader(importlib.abc.SourceLoader):
    def __init__(self, path, source):
        self.path = path
        self.source = source

    def get_data(self, path):
        if path != self.path:
            raise OSError(path)
        return self.source

    def get_filename(self, fullname):
        return self.path


def source_loader_decodes_a_cookie():
    source = '# coding: Latin-1\nx = "\u00fc"\n'.encode('latin-1')
    return _DataLoader('mod.py', source).get_source('mod')


def source_loader_universal_newlines():
    source = b'x = 1\r\ny = -13\rz = 2\n'
    return _DataLoader('mod.py', source).get_source('mod')


def source_loader_os_error():
    loader = _DataLoader('mod.py', b'')

    def raise_os_error(path):
        raise OSError
    loader.get_data = raise_os_error
    try:
        loader.get_source('pkg.mod')
    except ImportError as exc:
        return ['ImportError', exc.name, type(exc.__cause__).__name__]
    return 'no error'


def source_loader_is_package():
    pkg = _DataLoader('pkg/__init__.py', b'')
    mod = _DataLoader('pkg/mod.py', b'')
    return [pkg.is_package('pkg'), mod.is_package('pkg.mod'),
            pkg.is_package('pkg.__init__')]


def source_loader_get_code():
    code = _DataLoader('mod.py', b'value = 6 * 7\n').get_code('mod')
    namespace = {}
    exec(code, namespace)
    return [code.co_filename, namespace['value']]


class _Finder(importlib.abc.MetaPathFinder):
    def __init__(self, loaders):
        self.loaders = loaders

    def find_spec(self, fullname, path=None, target=None):
        loader = self.loaders.get(fullname)
        if loader is None:
            return None
        return importlib.util.spec_from_file_location(
            fullname, loader.path, loader=loader,
            submodule_search_locations=[] if loader.is_package(fullname) else None)


def source_loader_import():
    names = ('grail_abc_pkg', 'grail_abc_pkg.mod')
    finder = _Finder({
        'grail_abc_pkg': _DataLoader('/abc/grail_abc_pkg/__init__.py',
                                     b'_ = (__name__, __package__)\n'),
        'grail_abc_pkg.mod': _DataLoader('/abc/grail_abc_pkg/mod.py',
                                         b'_ = (__name__, __package__)\n'),
    })
    sys.meta_path.insert(0, finder)
    try:
        import grail_abc_pkg.mod as mod
        pkg = sys.modules['grail_abc_pkg']
        return [pkg._, mod._, pkg.__file__, mod.__file__,
                pkg.__loader__ is finder.loaders['grail_abc_pkg'],
                isinstance(pkg.__path__, list), hasattr(mod, '__path__')]
    finally:
        sys.meta_path.remove(finder)
        for name in names:
            sys.modules.pop(name, None)


def path_mtime_is_deprecated():
    class Stats(_DataLoader):
        def path_stats(self, path):
            return {'mtime': 1.5}
    with warnings.catch_warnings(record=True) as caught:
        warnings.simplefilter('always')
        mtime = Stats('foo.py', b'').path_mtime('foo.py')
    return [mtime, [(w.category.__name__, str(w.message)) for w in caught]]


def stat_defaults():
    plain = _DataLoader('foo.py', b'')
    out = []
    try:
        plain.path_stats('foo.py')
        out.append('no error')
    except OSError:
        out.append('OSError')
    try:
        _quiet(plain.path_mtime, 'foo.py')
        out.append('no error')
    except OSError:
        out.append('OSError')

    class Mtime(_DataLoader):
        def path_mtime(self, path):
            return 3
    out.append(Mtime('foo.py', b'').path_stats('foo.py'))
    return out


def _results():
    out = {}
    checks = {
        'loader_load_module_fresh': loader_load_module_fresh,
        'loader_load_module_reload': loader_load_module_reload,
        'loader_without_exec_module': loader_without_exec_module,
        'inspect_loader_exec_module': inspect_loader_exec_module,
        'inspect_loader_load_module': inspect_loader_load_module,
        'inspect_loader_get_code_none': inspect_loader_get_code_none,
        'source_loader_decodes_a_cookie': source_loader_decodes_a_cookie,
        'source_loader_universal_newlines': source_loader_universal_newlines,
        'source_loader_os_error': source_loader_os_error,
        'source_loader_is_package': source_loader_is_package,
        'source_loader_get_code': source_loader_get_code,
        'source_loader_import': source_loader_import,
        'path_mtime_is_deprecated': path_mtime_is_deprecated,
        'stat_defaults': stat_defaults,
    }
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'loader_load_module_fresh': [True, True, True, True, 'grail_abc_fresh', 'grail_abc_fresh', True],
    'loader_load_module_reload': [True, True],
    'loader_without_exec_module': 'ImportError',
    'inspect_loader_exec_module': 42,
    'inspect_loader_load_module': [7, True],
    'inspect_loader_get_code_none': 'ImportError',
    'source_loader_decodes_a_cookie': '# coding: Latin-1\nx = "\xfc"\n',
    'source_loader_universal_newlines': 'x = 1\ny = -13\nz = 2\n',
    'source_loader_os_error': ['ImportError', 'pkg.mod', 'OSError'],
    'source_loader_is_package': [True, False, False],
    'source_loader_get_code': ['mod.py', 42],
    'source_loader_import': [('grail_abc_pkg', 'grail_abc_pkg'), ('grail_abc_pkg.mod', 'grail_abc_pkg'), '/abc/grail_abc_pkg/__init__.py', '/abc/grail_abc_pkg/mod.py', True, True, False],
    'path_mtime_is_deprecated': [1, [('DeprecationWarning', 'SourceLoader.path_mtime is deprecated in favour of SourceLoader.path_stats().')]],
    'stat_defaults': ['OSError', 'OSError', {'mtime': 3}],
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
