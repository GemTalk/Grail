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

from . import ModuleSpec, _ModuleSpec, _Loader, _file_spec

# Grail loads .py source and nothing else: there are no .pyc files and no C
# extension modules, so these two lists are EMPTY rather than absent.  That is
# what lets pydoc's ``filename.endswith(tuple(BYTECODE_SUFFIXES))`` and its
# EXTENSION_SUFFIXES twin answer False and fall through to the source loader,
# instead of raising AttributeError -- the branches those guard reach
# SourcelessFileLoader and ExtensionFileLoader, which Grail has no use for and
# this module therefore does not pretend to provide.
SOURCE_SUFFIXES = ['.py']
BYTECODE_SUFFIXES = []
EXTENSION_SUFFIXES = []


def all_suffixes():
    """Every module suffix this implementation recognises."""
    return SOURCE_SUFFIXES + BYTECODE_SUFFIXES + EXTENSION_SUFFIXES


class PathFinder:
    """Meta path finder for sys.path and package __path__ attributes.

    Grail's native resolver plays this role inside the import system (it is
    not an entry on ``sys.meta_path``); this class is the Python-visible
    surface callers ask directly -- pytest's ``PathFinder.find_spec(name,
    [dir])``.  It searches only the entries it is given (or ``sys.path``),
    never Grail's own roots, which is what CPython's PathFinder does too.

    Each entry's finder comes from ``sys.path_importer_cache``, else from the
    first ``sys.path_hooks`` hook that takes the entry, as in CPython, and is
    cached there.  CPython's last hook is FileFinder's, which takes a
    directory; Grail's ``sys.path_hooks`` has none, so a directory no hook
    takes gets _DirectoryFinder, which plays it."""

    @staticmethod
    def invalidate_caches():
        """Call invalidate_caches() on every finder in
        ``sys.path_importer_cache`` that has it, and drop the entries that
        are None or a relative path, which a change of directory can make
        stale -- CPython's implementation.  CPython also clears
        importlib.metadata's cache, which only holds anything once that
        module is loaded."""
        import os
        import sys
        for name, finder in list(sys.path_importer_cache.items()):
            if finder is None or not os.path.isabs(name):
                del sys.path_importer_cache[name]
            elif hasattr(finder, 'invalidate_caches'):
                finder.invalidate_caches()
        metadata = sys.modules.get('importlib.metadata')
        if metadata is not None:
            metadata.MetadataPathFinder.invalidate_caches()

    @staticmethod
    def _path_hooks(path):
        """The finder the first ``sys.path_hooks`` hook makes for ``path``,
        else _DirectoryFinder for a directory, else None.  An empty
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
            return _DirectoryFinder(path)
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


class _DirectoryFinder:
    """The path entry finder of a directory: the part of CPython's FileFinder
    PathFinder needs.  A package (a directory with ``__init__.py``) or a
    module file is found; a directory with no ``__init__.py`` is a namespace
    portion, and a module file beside it wins, as in FileFinder."""

    def __init__(self, path):
        self.path = path

    def __repr__(self):
        return 'FileFinder(%r)' % (self.path,)

    def invalidate_caches(self):
        """Nothing is cached."""

    def find_spec(self, fullname, target=None):
        import os
        base = os.path.join(self.path, fullname.rpartition('.')[2])
        is_dir = os.path.isdir(base)
        if is_dir:
            init = os.path.join(base, '__init__.py')
            if os.path.isfile(init):
                # Grail's ModuleSpec is positional: name, loader, origin,
                # submodule_search_locations.  _file_spec locates it, as
                # FileFinder's spec_from_file_location does (#2955).
                return _file_spec(fullname, SourceFileLoader(fullname, init),
                                  init, [base])
        py = base + '.py'
        if os.path.isfile(py):
            return _file_spec(fullname, SourceFileLoader(fullname, py), py)
        if is_dir:
            return ModuleSpec(fullname, None, None, [base])
        return None


class SourceFileLoader:
    """Loader for a .py file.  Grail's own importer compiles modules itself, so
    this carries the file's identity -- name, path, source -- for code that
    inspects a spec's loader."""

    def __init__(self, fullname, path):
        self.name = fullname
        self.path = path

    def get_filename(self, name=None):
        return self.path

    def get_data(self, path):
        with open(path, 'rb') as fh:
            return fh.read()

    def get_source(self, fullname):
        return self.get_data(self.path).decode('utf-8')

    def is_package(self, fullname):
        import os
        return os.path.basename(self.path) == '__init__.py'


class NamespaceLoader:
    """The loader of a namespace package (no __init__.py)."""

    def __init__(self, name, path, path_finder):
        self.name = name
        self._path = path
        self._path_finder = path_finder

    def is_package(self, fullname):
        return True

    def get_source(self, fullname):
        return ''

    def create_module(self, spec):
        return None

    def exec_module(self, module):
        pass


__all__ = ['ModuleSpec', 'SOURCE_SUFFIXES', 'BYTECODE_SUFFIXES',
           'EXTENSION_SUFFIXES', 'all_suffixes', 'PathFinder',
           'SourceFileLoader', 'NamespaceLoader']
