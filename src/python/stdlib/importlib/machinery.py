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

from . import ModuleSpec, _ModuleSpec, _Loader, _SourceFileLoader
from . import _bootstrap
from ._bootstrap import BuiltinImporter, FrozenImporter

# A .pyc is a Grail .pyc (SourcelessFileLoader below), so BYTECODE_SUFFIXES is
# CPython's.  Grail's import system finds extension modules by a search of its
# own (importlib >> ___moduleNameToSoPath___:), so EXTENSION_SUFFIXES is EMPTY
# rather than absent: pydoc's ``filename.endswith(tuple(EXTENSION_SUFFIXES))``
# answers False instead of raising AttributeError, and a FileFinder finds no
# extension module.
SOURCE_SUFFIXES = ['.py']
BYTECODE_SUFFIXES = ['.pyc']
EXTENSION_SUFFIXES = []


def all_suffixes():
    """Every module suffix this implementation recognises."""
    return SOURCE_SUFFIXES + BYTECODE_SUFFIXES + EXTENSION_SUFFIXES


def __getattr__(name):
    # CPython 3.14.8's: two names deprecated since 3.12 for the list
    # BYTECODE_SUFFIXES is.  Each answers that list, with CPython's
    # DeprecationWarning.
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


# SourceFileLoader is the import's own loader class (PySourceFileLoader),
# stamped into the parent package as ``_SourceFileLoader`` the way ModuleSpec
# is, not a second class defined here (#3041).  The import gives every module
# loaded from a .py file an instance of it, so ``isinstance(mod.__loader__,
# SourceFileLoader)`` holds, and a loader built for the same file -- by
# pydoc.importfile, spec_from_file_location or a FileFinder -- is equal to the
# module's: FileLoader.__eq__ compares the two classes.  Its methods are the
# class's env-1 methods (PySourceFileLoader.extension.st): __init__,
# __eq__/__hash__, get_filename, get_data, get_source, get_code, is_package,
# get_resource_reader, create_module, exec_module and load_module.
SourceFileLoader = _SourceFileLoader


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


class AppleFrameworkLoader(ExtensionFileLoader):
    """A loader for modules that have been packaged as frameworks for
    compatibility with Apple's iOS App Store policies.
    """

    # CPython 3.14.8's, with os.path for its _path_split and _path_join.  Only
    # an iOS build of CPython's FileFinder makes one, so Grail never does; it
    # is here because importlib.machinery names it.

    def create_module(self, spec):
        import os
        # If the ModuleSpec has been created by the FileFinder, it will have
        # been created with an origin pointing to the .fwork file. We need to
        # redirect this to the location in the Frameworks folder, using the
        # content of the .fwork file.
        if spec.origin.endswith(".fwork"):
            with open(spec.origin, 'rb') as file:
                framework_binary = file.read().decode().strip()
            bundle_path = os.path.split(sys.executable)[0]
            spec.origin = os.path.join(bundle_path, framework_binary)

        # If the loader is created based on the spec for a loaded module, the
        # path will be pointing at the Framework location. If this occurs,
        # get the original .fwork location to use as the module's __file__.
        if self.path.endswith(".fwork"):
            path = self.path
        else:
            with open(self.path + ".origin", 'rb') as file:
                origin = file.read().decode().strip()
                bundle_path = os.path.split(sys.executable)[0]
                path = os.path.join(bundle_path, origin)

        module = _bootstrap._call_with_frames_removed(_imp.create_dynamic, spec)

        _bootstrap._verbose_message(
            "Apple framework extension module {!r} loaded from {!r} (path {!r})",
            spec.name,
            spec.origin,
            path,
        )

        # Ensure that the __file__ points at the .fwork location
        try:
            module.__file__ = path
        except AttributeError:
            # Not important enough to report.
            # (The error is also ignored in _bootstrap._init_module_attrs or
            # import_run_extension in import.c)
            pass

        return module


class SourcelessFileLoader:

    """Loader which handles sourceless file imports."""

    # CPython 3.14.8's, with what it inherits from FileLoader and _LoaderBasics
    # written in, as ExtensionFileLoader has it.  The file is a Grail .pyc:
    # CPython's 16-byte header, then marshal.dumps(code) (see the .pyc helpers
    # in _bootstrap_external).

    def __init__(self, fullname, path):
        """Cache the module name and the path to the file found by the
        finder."""
        self.name = fullname
        self.path = path

    def __eq__(self, other):
        return (self.__class__ == other.__class__ and
                self.__dict__ == other.__dict__)

    def __hash__(self):
        return hash(self.name) ^ hash(self.path)

    def get_code(self, fullname):
        from ._bootstrap_external import _classify_pyc, _compile_bytecode
        path = self.get_filename(fullname)
        data = self.get_data(path)
        # Call _classify_pyc to do basic validation of the pyc but ignore the
        # result. There's no source to check against.
        exc_details = {
            'name': fullname,
            'path': path,
        }
        _classify_pyc(data, fullname, exc_details)
        return _compile_bytecode(
            memoryview(data)[16:],
            name=fullname,
            bytecode_path=path,
        )

    def get_source(self, fullname):
        """Return None as there is no source code."""
        return None

    def is_package(self, fullname):
        """Concrete implementation of InspectLoader.is_package by checking if
        the path returned by get_filename has a filename of '__init__.py'."""
        import os
        filename = os.path.split(self.get_filename(fullname))[1]
        filename_base = filename.rsplit('.', 1)[0]
        tail_name = fullname.rpartition('.')[2]
        return filename_base == '__init__' and tail_name != '__init__'

    def create_module(self, spec):
        """Use default semantics for module creation."""

    def exec_module(self, module):
        """Execute the module."""
        code = self.get_code(module.__name__)
        if code is None:
            raise ImportError(f'cannot load module {module.__name__!r} when '
                              'get_code() returns None')
        _bootstrap._call_with_frames_removed(exec, code, module.__dict__)

    @_check_name
    def load_module(self, fullname):
        """Load a module from a file.

        This method is deprecated.  Use exec_module() instead.

        """
        return _bootstrap._load_module_shim(self, fullname)

    @_check_name
    def get_filename(self, fullname):
        """Return the path to the source file as found by the finder."""
        return self.path

    def get_data(self, path):
        """Return the data from path as raw bytes."""
        with open(path, 'rb') as file:
            return file.read()

    @_check_name
    def get_resource_reader(self, module):
        from importlib.readers import FileReader
        return FileReader(self)


def _sourceless_spec(name, path):
    """GRAIL: the spec of a module the import system found only as a .pyc
    (importlib class >> ___loadSourcelessModuleIfAny___:), the one CPython's
    FileFinder makes for it."""
    from .util import spec_from_file_location
    return spec_from_file_location(name, path,
                                   loader=SourcelessFileLoader(name, path))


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
# pkgutil: CPython's _get_supported_file_loaders(), without its extension
# loader (Grail's extension modules load natively).
_LOADER_DETAILS = ((SourceFileLoader, SOURCE_SUFFIXES),
                   (SourcelessFileLoader, BYTECODE_SUFFIXES))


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
        from .util import _path_abspath
        loaders = []
        for loader, suffixes in loader_details:
            loaders.extend((suffix, loader) for suffix in suffixes)
        self._loaders = loaders
        if not path or path == '.':
            self.path = os.getcwd()
        else:
            self.path = _path_abspath(path)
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


# CPython 3.14.8's.  The two deprecated names are __getattr__'s.
__all__ = ['AppleFrameworkLoader', 'BYTECODE_SUFFIXES', 'BuiltinImporter',
           'DEBUG_BYTECODE_SUFFIXES', 'EXTENSION_SUFFIXES',
           'ExtensionFileLoader', 'FileFinder', 'FrozenImporter', 'ModuleSpec',
           'NamespaceLoader', 'OPTIMIZED_BYTECODE_SUFFIXES', 'PathFinder',
           'SOURCE_SUFFIXES', 'SourceFileLoader', 'SourcelessFileLoader',
           'WindowsRegistryFinder', 'all_suffixes']
