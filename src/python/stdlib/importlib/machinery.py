# Minimal `importlib.machinery` Python facade for Grail.  Re-exports the few
# names callers actually reach for from the parent ``importlib`` package, which
# is itself a stub over Grail's Smalltalk loader.
#
# ModuleSpec is deliberately the SAME object the parent package exposes -- the
# one Smalltalk ModuleSpec class (src/smalltalk/Python/ModuleSpec.gs).  The
# parent's own comment already promises this: "``from importlib.machinery import
# ModuleSpec``, ``spec_from_file_location`` and ``mod.__spec__`` therefore all
# answer the same type."  Defining a second class here would break exactly the
# isinstance() that comment is about.

import _imp
import sys
import warnings as _warnings

from . import ModuleSpec, _ModuleSpec, _Loader
from . import _bootstrap
from ._bootstrap import BuiltinImporter, FrozenImporter

# Grail loads no .pyc files, and its import system finds extension modules by
# a search of its own (importlib >> ___moduleNameToSoPath___:), so these two
# lists are EMPTY rather than absent.  That is what lets pydoc's
# ``filename.endswith(tuple(BYTECODE_SUFFIXES))`` and its EXTENSION_SUFFIXES
# twin answer False and fall through to the source loader, instead of raising
# AttributeError; and a FileFinder finds no extension module.
SOURCE_SUFFIXES = ['.py']
BYTECODE_SUFFIXES = []
EXTENSION_SUFFIXES = []


def all_suffixes():
    """Every module suffix this implementation recognises."""
    return SOURCE_SUFFIXES + BYTECODE_SUFFIXES + EXTENSION_SUFFIXES


def __getattr__(name):
    # CPython 3.14.8's: two names deprecated since 3.12 for the list
    # BYTECODE_SUFFIXES is.  Each answers that list, which is empty here (see
    # above), with CPython's DeprecationWarning.
    if name == 'DEBUG_BYTECODE_SUFFIXES':
        _warnings.warn('importlib.machinery.DEBUG_BYTECODE_SUFFIXES is '
                       'deprecated; use importlib.machinery.BYTECODE_SUFFIXES '
                       'instead.',
                       DeprecationWarning, stacklevel=2)
        return BYTECODE_SUFFIXES
    elif name == 'OPTIMIZED_BYTECODE_SUFFIXES':
        _warnings.warn('importlib.machinery.OPTIMIZED_BYTECODE_SUFFIXES is '
                       'deprecated; use importlib.machinery.BYTECODE_SUFFIXES '
                       'instead.',
                       DeprecationWarning, stacklevel=2)
        return BYTECODE_SUFFIXES

    raise AttributeError(f'module {__name__!r} has no attribute {name!r}')


class PathFinder:
    """Meta path finder for sys.path and package __path__ attributes.

    Grail's native resolver plays this role inside the import system.  This
    class is ``sys.meta_path``'s last entry, as CPython's is, and marks where
    in the list that search runs (#3091), but the import does not call it:
    it is the Python-visible surface callers ask directly -- pytest's
    ``PathFinder.find_spec(name, [dir])``.  It searches only the entries it is given (or ``sys.path``),
    never Grail's own roots, which is what CPython's PathFinder does too.

    Each entry's finder comes from ``sys.path_importer_cache``, else from the
    first ``sys.path_hooks`` hook that takes the entry, as in CPython, and is
    cached there.  CPython's last hook is FileFinder's, which takes a
    directory; Grail's ``sys.path_hooks`` has none, so a directory no hook
    takes gets a FileFinder here."""

    @staticmethod
    def invalidate_caches():
        """Call invalidate_caches() on every finder in
        ``sys.path_importer_cache`` that has it, and drop the entries that
        are None or a relative path, which a change of directory can make
        stale -- CPython's implementation.  CPython also clears
        importlib.metadata's cache, which only holds anything once that
        module is loaded, and has every namespace package's ``__path__``
        find its portions again when next read."""
        import os
        import sys
        from . import _NamespacePath
        for name, finder in list(sys.path_importer_cache.items()):
            if finder is None or not os.path.isabs(name):
                del sys.path_importer_cache[name]
            elif hasattr(finder, 'invalidate_caches'):
                finder.invalidate_caches()
        _NamespacePath.___invalidate___()
        metadata = sys.modules.get('importlib.metadata')
        if metadata is not None:
            metadata.MetadataPathFinder.invalidate_caches()

    @staticmethod
    def _path_hooks(path):
        """The finder the first ``sys.path_hooks`` hook makes for ``path``,
        else a FileFinder for a directory, else None.  An empty
        ``sys.path_hooks`` warns, as in CPython."""
        import os
        import sys
        import warnings
        if sys.path_hooks is not None and not sys.path_hooks:
            warnings.warn('sys.path_hooks is empty', ImportWarning)
        for hook in sys.path_hooks:
            try:
                return hook(path)
            except ImportError:
                continue
        if os.path.isdir(path):
            return FileFinder(path, *_LOADER_DETAILS)
        return None

    @classmethod
    def _path_importer_cache(cls, path):
        """The finder for a path entry, from ``sys.path_importer_cache`` or
        made and cached there (None when nothing takes it).  '' is the
        current directory; when that cannot be read the entry is skipped
        and nothing is cached, as in CPython (bpo-22834, gh-115911)."""
        import os
        import sys
        if path == '':
            try:
                path = os.getcwd()
            except (FileNotFoundError, PermissionError):
                return None
        try:
            finder = sys.path_importer_cache[path]
        except KeyError:
            finder = cls._path_hooks(path)
            sys.path_importer_cache[path] = finder
        return finder

    @classmethod
    def find_spec(cls, fullname, path=None, target=None):
        """The spec of the first entry's finder that answers one with a
        loader; else a namespace package of the portions found on the way;
        else None.  An entry that is not a str is skipped, as in CPython."""
        import sys
        if path is None:
            path = sys.path
        namespace = []
        for entry in path:
            if not isinstance(entry, str):
                continue
            finder = cls._path_importer_cache(entry)
            if finder is None:
                continue
            spec = finder.find_spec(fullname, target)
            if spec is None:
                continue
            if spec.loader is not None:
                return spec
            portions = spec.submodule_search_locations
            if portions is None:
                raise ImportError('spec missing loader')
            namespace.extend(portions)
        if namespace:
            return ModuleSpec(fullname, None, None, namespace)
        return None


class SourceFileLoader:
    """Loader for a .py file.  Grail's own importer compiles modules itself, so
    this carries the file's identity -- name, path, source -- for code that
    inspects a spec's loader."""

    def __init__(self, fullname, path):
        self.name = fullname
        self.path = path

    def __eq__(self, other):
        """CPython's FileLoader.__eq__: a loader for the same name and file
        is equal."""
        return (self.__class__ == other.__class__ and
                self.__dict__ == other.__dict__)

    def __hash__(self):
        return hash(self.name) ^ hash(self.path)

    def get_filename(self, name=None):
        return self.path

    def get_data(self, path):
        with open(path, 'rb') as fh:
            return fh.read()

    def get_source(self, fullname):
        """CPython's SourceLoader.get_source: the file's bytes decoded as
        PEP 263 says, by a BOM or a coding cookie, with universal newlines."""
        from importlib.util import decode_source
        try:
            source_bytes = self.get_data(self.path)
        except OSError as exc:
            raise ImportError('source not available through get_data()',
                              name=fullname) from exc
        return decode_source(source_bytes)

    def get_code(self, fullname):
        """The module's code object, compiled from its source as CPython's
        source_to_code does.  runpy runs a module by it."""
        return compile(self.get_source(fullname), self.path, 'exec',
                       dont_inherit=True)

    def is_package(self, fullname):
        import os
        return os.path.basename(self.path) == '__init__.py'

    def get_resource_reader(self, name=None):
        """CPython's FileLoader.get_resource_reader: importlib.resources reads
        a module's resources through a FileReader over its directory."""
        if name is not None and name != self.name:
            raise ImportError(f'loader for {self.name} cannot handle {name}',
                              name=name)
        from importlib.readers import FileReader
        return FileReader(self)

    def create_module(self, spec):
        """Use default semantics for module creation."""

    def load_module(self, fullname):
        """CPython's FileLoader.load_module: deprecated, and kept, as in
        3.14, over exec_module (importlib._bootstrap._load_module_shim)."""
        if fullname is None:
            fullname = self.name
        elif fullname != self.name:
            raise ImportError(f'loader for {self.name} cannot handle {fullname}',
                              name=fullname)
        from importlib import _bootstrap
        return _bootstrap._load_module_shim(self, fullname)

    def exec_module(self, module):
        """Execute the module: CPython's _LoaderBasics.exec_module, which
        pydoc's importfile reaches through importlib._bootstrap._load."""
        code = self.get_code(module.__name__)
        if code is None:
            raise ImportError(f'cannot load module {module.__name__!r} when '
                              'get_code() returns None')
        exec(code, module.__dict__)


class NamespaceLoader:
    """The loader of a namespace package (no __init__.py).

    The import system gives every namespace package one, as CPython's
    ``_init_module_attrs`` does (``importlib >> ___namespaceLoaderFor___:path:``),
    and stores it as both ``__loader__`` and ``__spec__.loader``.  ``_path`` is
    the package's ``__path__``, the same object: a ``_NamespacePath``, which
    finds the portions again when sys.path changes (#2992).  CPython's
    ``__init__`` builds a new ``_NamespacePath`` from ``name``, ``path`` and
    ``path_finder``; Grail's import system hands it the package's own."""

    def __init__(self, name, path, path_finder):
        self._path = path

    def is_package(self, fullname):
        return True

    def get_source(self, fullname):
        return ''

    def get_code(self, fullname):
        return compile('', '<string>', 'exec', dont_inherit=True)

    def create_module(self, spec):
        """Use default semantics for module creation."""
        return None

    def exec_module(self, module):
        pass

    def get_resource_reader(self, module):
        """CPython's: the resources of every portion of the package."""
        from importlib.readers import NamespaceReader
        return NamespaceReader(self._path)


def _check_name(method):
    """Decorator to verify that the module being requested matches the one the
    loader can handle.

    The first argument (self) must define _name which the second argument is
    compared against. If the comparison fails then ImportError is raised.

    """
    def _check_name_wrapper(self, name=None, *args, **kwargs):
        if name is None:
            name = self.name
        elif self.name != name:
            raise ImportError('loader for %s cannot handle %s' %
                                (self.name, name), name=name)
        return method(self, name, *args, **kwargs)

    _bootstrap._wrap(_check_name_wrapper, method)
    return _check_name_wrapper


class ExtensionFileLoader:

    """Loader for extension modules.

    The constructor is designed to work with FileFinder.

    """

    # CPython 3.14.8's, with what it inherits from FileLoader and _LoaderBasics
    # written in, as SourceFileLoader has it.  Grail's CPython shim makes the
    # module (_imp.create_dynamic).  Grail's import system loads an extension
    # module without one, and a FileFinder makes one for no file, since
    # EXTENSION_SUFFIXES is empty.

    def __init__(self, name, path):
        self.name = name
        self.path = path

    def __eq__(self, other):
        return (self.__class__ == other.__class__ and
                self.__dict__ == other.__dict__)

    def __hash__(self):
        return hash(self.name) ^ hash(self.path)

    def create_module(self, spec):
        """Create an uninitialized extension module"""
        module = _bootstrap._call_with_frames_removed(
            _imp.create_dynamic, spec)
        _bootstrap._verbose_message('extension module {!r} loaded from {!r}',
                         spec.name, self.path)
        return module

    def exec_module(self, module):
        """Initialize an extension module"""
        _bootstrap._call_with_frames_removed(_imp.exec_dynamic, module)
        _bootstrap._verbose_message('extension module {!r} executed from {!r}',
                         self.name, self.path)

    def is_package(self, fullname):
        """Return True if the extension module is a package."""
        import os
        file_name = os.path.split(self.path)[1]
        return any(file_name == '__init__' + suffix
                   for suffix in EXTENSION_SUFFIXES)

    def get_code(self, fullname):
        """Return None as an extension module cannot create a code object."""
        return None

    def get_source(self, fullname):
        """Return None as extension modules have no source code."""
        return None

    @_check_name
    def get_filename(self, fullname):
        """Return the path to the source file as found by the finder."""
        return self.path

    @_check_name
    def load_module(self, fullname):
        """Load a module from a file.

        This method is deprecated.  Use exec_module() instead.

        """
        return _bootstrap._load_module_shim(self, fullname)

    def get_data(self, path):
        """Return the data from path as raw bytes."""
        with open(path, 'rb') as file:
            return file.read()


# CPython 3.14.8's, from _bootstrap_external.  Grail runs on POSIX, where
# CPython never imports winreg, so a search there raises NameError, as
# CPython's does.
_MS_WINDOWS = False


class WindowsRegistryFinder:

    """Meta path finder for modules declared in the Windows registry."""

    REGISTRY_KEY = (
        'Software\\Python\\PythonCore\\{sys_version}'
        '\\Modules\\{fullname}')
    REGISTRY_KEY_DEBUG = (
        'Software\\Python\\PythonCore\\{sys_version}'
        '\\Modules\\{fullname}\\Debug')
    DEBUG_BUILD = (_MS_WINDOWS and '_d.pyd' in EXTENSION_SUFFIXES)

    @staticmethod
    def _open_registry(key):
        try:
            return winreg.OpenKey(winreg.HKEY_CURRENT_USER, key)
        except OSError:
            return winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, key)

    @classmethod
    def _search_registry(cls, fullname):
        if cls.DEBUG_BUILD:
            registry_key = cls.REGISTRY_KEY_DEBUG
        else:
            registry_key = cls.REGISTRY_KEY
        key = registry_key.format(fullname=fullname,
                                  sys_version='%d.%d' % sys.version_info[:2])
        try:
            with cls._open_registry(key) as hkey:
                filepath = winreg.QueryValue(hkey, '')
        except OSError:
            return None
        return filepath

    @classmethod
    def find_spec(cls, fullname, path=None, target=None):
        _warnings.warn('importlib.machinery.WindowsRegistryFinder is '
                       'deprecated; use site configuration instead. '
                       'Future versions of Python may not enable this '
                       'finder by default.',
                       DeprecationWarning, stacklevel=2)

        import os
        from ._bootstrap_external import _get_supported_file_loaders
        filepath = cls._search_registry(fullname)
        if filepath is None:
            return None
        try:
            os.stat(filepath)
        except OSError:
            return None
        for loader, suffixes in _get_supported_file_loaders():
            if filepath.endswith(tuple(suffixes)):
                spec = _bootstrap.spec_from_loader(fullname,
                                                   loader(fullname, filepath),
                                                   origin=filepath)
                return spec


# The loader details a directory's FileFinder gets from PathFinder and
# pkgutil: CPython's _get_supported_file_loaders(), reduced to the source files
# Grail loads (its extension modules load natively, and there is no bytecode).
_LOADER_DETAILS = ((SourceFileLoader, SOURCE_SUFFIXES),)


class FileFinder:
    """CPython's FileFinder: the path entry finder of a directory, which
    PathFinder makes for one and ``pkgutil`` reports as a module's
    ``module_finder`` (test_runpy test_pkgutil_walk_packages checks the
    type).  ``path`` is absolute, the current directory for '' or '.', as in
    CPython.

    It searches as CPython's does: each ``(loader, suffixes)`` pair of
    ``loader_details`` in the order given, a package's ``__init__<suffix>``
    before a ``<name><suffix>`` file, and the spec made by
    spec_from_file_location with an instance of that loader; a directory
    with none of them is a namespace portion.  So one made with no details
    finds only namespace portions, as CPython's does; PathFinder and pkgutil
    give it _LOADER_DETAILS.  CPython caches the directory's listing and
    re-reads it when its mtime changes; this reads the directory on every
    find_spec, so there is nothing to invalidate.  It keeps CPython's
    ``_path_mtime``, the mtime of the listing it cached, at -1, CPython's
    "nothing cached", and invalidate_caches sets it back to -1 as CPython's
    does (test_finder's test_invalidate_caches sets it and reads it back)."""

    def __init__(self, path, *loader_details):
        import os
        loaders = []
        for loader, suffixes in loader_details:
            loaders.extend((suffix, loader) for suffix in suffixes)
        self._loaders = loaders
        if not path or path == '.':
            self.path = os.getcwd()
        else:
            self.path = os.path.abspath(path)
        self._path_mtime = -1

    def __repr__(self):
        return f'FileFinder({self.path!r})'

    def invalidate_caches(self):
        """Nothing is cached, so this only resets ``_path_mtime`` to -1, as
        CPython's does."""
        self._path_mtime = -1

    @classmethod
    def path_hook(cls, *loader_details):
        """A ``sys.path_hooks`` hook that makes a FileFinder with these
        loader details for a directory, and refuses anything else with
        ImportError, as CPython's does.  '' is the current directory, as
        in CPython's ``_path_isdir``."""
        def path_hook_for_FileFinder(path):
            import os
            if not os.path.isdir(path or os.getcwd()):
                raise ImportError('only directories are supported', path=path)
            return cls(path, *loader_details)
        return path_hook_for_FileFinder

    def find_spec(self, fullname, target=None):
        import os
        from .util import spec_from_file_location
        base = os.path.join(self.path, fullname.rpartition('.')[2])
        is_namespace = False
        if os.path.isdir(base):
            for suffix, loader in self._loaders:
                init = os.path.join(base, '__init__' + suffix)
                if os.path.isfile(init):
                    return spec_from_file_location(
                        fullname, init, loader=loader(fullname, init),
                        submodule_search_locations=[base])
            is_namespace = True
        for suffix, loader in self._loaders:
            full = base + suffix
            if os.path.isfile(full):
                return spec_from_file_location(
                    fullname, full, loader=loader(fullname, full),
                    submodule_search_locations=None)
        if is_namespace:
            return ModuleSpec(fullname, None, None, [base])
        return None


__all__ = ['ModuleSpec', 'SOURCE_SUFFIXES', 'BYTECODE_SUFFIXES',
           'EXTENSION_SUFFIXES', 'all_suffixes', 'PathFinder', 'FileFinder',
           'SourceFileLoader', 'NamespaceLoader', 'BuiltinImporter',
           'FrozenImporter', 'WindowsRegistryFinder', 'ExtensionFileLoader']
