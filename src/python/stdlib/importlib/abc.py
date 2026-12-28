"""``importlib.abc`` -- the abstract base classes of the import protocol.

CPython's module subclasses its frozen bootstrap classes; Grail's importer is
Smalltalk, so these are the ABCs alone, with the concrete defaults CPython's
versions carry.  Those include what CPython's ``_bootstrap_external`` gives
InspectLoader (``_LoaderBasics``): a loader that defines only ``get_data``
and ``get_filename`` can be imported from, and ``load_module`` goes through
``_bootstrap._load_module_shim`` as in CPython.  SourceLoader inherits
``_bootstrap_external.SourceLoader``, CPython's, so it reads a module's .pyc
and writes one as CPython's does.  What matters to callers is that a finder or loader written
against them -- pytest's AssertionRewritingHook subclasses MetaPathFinder and
Loader -- can be defined and installed on ``sys.meta_path``, which Grail
consults (``importlib >> ___loadFromSpec___:name:``).

``Traversable`` and ``TraversableResources`` are deliberately absent: CPython
3.14 removed them from here (see ``importlib.resources.abc``).
"""

import abc

from . import _bootstrap_external
from . import machinery


__all__ = [
    'Loader', 'MetaPathFinder', 'PathEntryFinder',
    'ResourceLoader', 'InspectLoader', 'ExecutionLoader',
    'FileLoader', 'SourceLoader',
]


class Loader(metaclass=abc.ABCMeta):
    """Abstract base class for import loaders."""

    def create_module(self, spec):
        """Return a module to initialize, or None for the default module."""
        return None

    # exec_module() is deliberately not defined here: the import machinery
    # tests for it with hasattr to choose between it and load_module().

    def load_module(self, fullname):
        """Return the loaded module, added to sys.modules with its
        import-related attributes set.

        Deprecated in favour of exec_module(), which it runs, as CPython's
        does; without one it raises ImportError."""
        if not hasattr(self, 'exec_module'):
            raise ImportError
        # Warning implemented in _load_module_shim().
        from importlib import _bootstrap
        return _bootstrap._load_module_shim(self, fullname)


def _exec_module(loader, module):
    """CPython's _LoaderBasics.exec_module: run the loader's code for the
    module in the module's namespace."""
    code = loader.get_code(module.__name__)
    if code is None:
        raise ImportError(f'cannot load module {module.__name__!r} when '
                          'get_code() returns None')
    exec(code, module.__dict__)


def _load_module(loader, fullname):
    """CPython's _LoaderBasics.load_module, which is deprecated."""
    # Warning implemented in _load_module_shim().
    from importlib import _bootstrap
    return _bootstrap._load_module_shim(loader, fullname)


class MetaPathFinder(metaclass=abc.ABCMeta):
    """Abstract base class for import finders on sys.meta_path."""

    def invalidate_caches(self):
        """An optional method for clearing the finder's cache, if any."""

MetaPathFinder.register(machinery.BuiltinImporter)
MetaPathFinder.register(machinery.FrozenImporter)
MetaPathFinder.register(machinery.PathFinder)
MetaPathFinder.register(machinery.WindowsRegistryFinder)


class PathEntryFinder(metaclass=abc.ABCMeta):
    """Abstract base class for path entry finders used by PathFinder."""

    def invalidate_caches(self):
        """An optional method for clearing the finder's cache, if any."""

PathEntryFinder.register(machinery.FileFinder)


class ResourceLoader(Loader):
    """Abstract base class for loaders which can return data from storage."""

    @abc.abstractmethod
    def get_data(self, path):
        raise OSError


class InspectLoader(Loader):
    """Abstract base class for loaders which support inspection of modules."""

    def is_package(self, fullname):
        raise ImportError

    def get_code(self, fullname):
        source = self.get_source(fullname)
        if source is None:
            return None
        return self.source_to_code(source)

    @abc.abstractmethod
    def get_source(self, fullname):
        raise ImportError

    @staticmethod
    def source_to_code(data, path='<string>'):
        return compile(data, path, 'exec', dont_inherit=True)

    def exec_module(self, module):
        """Execute the module: CPython's _LoaderBasics.exec_module."""
        _exec_module(self, module)

    def load_module(self, fullname):
        """Return the loaded module.  Deprecated: CPython's
        _LoaderBasics.load_module."""
        return _load_module(self, fullname)


InspectLoader.register(machinery.BuiltinImporter)
InspectLoader.register(machinery.FrozenImporter)
InspectLoader.register(machinery.NamespaceLoader)


class ExecutionLoader(InspectLoader):
    """Abstract base class for loaders that wish to support the execution of
    modules as scripts."""

    @abc.abstractmethod
    def get_filename(self, fullname):
        raise ImportError

    def get_code(self, fullname):
        source = self.get_source(fullname)
        if source is None:
            return None
        try:
            path = self.get_filename(fullname)
        except ImportError:
            return self.source_to_code(source)
        return self.source_to_code(source, path)

ExecutionLoader.register(machinery.ExtensionFileLoader)


class FileLoader(ResourceLoader, ExecutionLoader):
    """Abstract base class partially implementing the ResourceLoader and
    ExecutionLoader ABCs."""

    # __init__, __eq__, __hash__, load_module, get_filename and
    # get_resource_reader are CPython 3.14.8's (_bootstrap_external.FileLoader,
    # its base): a name the loader does not load is ImportError, and no name
    # means the loader's own.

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

    @machinery._check_name
    def load_module(self, fullname):
        """Load a module from a file.

        This method is deprecated.  Use exec_module() instead.

        """
        # The only reason for this method is for the name check.
        # Issue #14857: Avoid the zero-argument form of super so the implementation
        # of that form can be updated without breaking the frozen module.
        return super(FileLoader, self).load_module(fullname)

    @machinery._check_name
    def get_filename(self, fullname):
        """Return the path to the source file as found by the finder."""
        return self.path

    @machinery._check_name
    def get_resource_reader(self, module):
        from importlib.readers import FileReader
        return FileReader(self)

    def get_data(self, path):
        with open(path, 'rb') as fh:
            return fh.read()

    def get_source(self, fullname):
        return self.get_data(self.get_filename(fullname)).decode('utf-8')

FileLoader.register(machinery.SourceFileLoader)
FileLoader.register(machinery.SourcelessFileLoader)


class SourceLoader(_bootstrap_external.SourceLoader, ResourceLoader, ExecutionLoader):

    """Abstract base class for loading source code (and optionally any
    corresponding bytecode).

    To support loading from source code, the abstractmethods inherited from
    ResourceLoader and ExecutionLoader need to be implemented. To also support
    loading from bytecode, the optional methods specified directly by this ABC
    is required.

    Inherited abstractmethods not implemented in this ABC:

        * ResourceLoader.get_data
        * ExecutionLoader.get_filename

    """

    # CPython 3.14.8's.  get_source, source_to_code and get_code, which reads
    # and writes the .pyc, are _bootstrap_external.SourceLoader's; is_package
    # is _LoaderBasics', which CPython's base has and Grail's does not.

    def path_mtime(self, path):
        """Return the (int) modification time for the path (str)."""
        import warnings
        warnings.warn('SourceLoader.path_mtime is deprecated in favour of '
                      'SourceLoader.path_stats().',
                      DeprecationWarning, stacklevel=2)
        if self.path_stats.__func__ is SourceLoader.path_stats:
            raise OSError
        return int(self.path_stats(path)['mtime'])

    def path_stats(self, path):
        """Return a metadata dict for the source pointed to by the path (str).
        Possible keys:
        - 'mtime' (mandatory) is the numeric timestamp of last source
          code modification;
        - 'size' (optional) is the size in bytes of the source code.
        """
        if self.path_mtime.__func__ is SourceLoader.path_mtime:
            raise OSError
        return {'mtime': self.path_mtime(path)}

    def set_data(self, path, data):
        """Write the bytes to the path (if possible).

        Accepts a str path and data as bytes.

        Any needed intermediary directories are to be created. If for some
        reason the file cannot be written because of permissions, fail
        silently.
        """

    def is_package(self, fullname):
        """Concrete implementation of InspectLoader.is_package by checking if
        the path returned by get_filename has a filename of '__init__.py'."""
        import os
        filename = os.path.split(self.get_filename(fullname))[1]
        filename_base = filename.rsplit('.', 1)[0]
        tail_name = fullname.rpartition('.')[2]
        return filename_base == '__init__' and tail_name != '__init__'

SourceLoader.register(machinery.SourceFileLoader)
