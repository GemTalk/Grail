"""The part of CPython's ``importlib._bootstrap_external`` that Grail needs.

CPython's real module is the filesystem import machinery -- path finders,
source loaders, bytecode caches.  Grail's importer is Smalltalk, so none of
that applies.  What DOES apply is two helpers.  One ended up living here for
historical reasons, and the warning machinery calls it on every
``warn_explicit(module_globals=...)``:

    _bless_my_loader(module_globals) -> the module's loader, or None

The other is what ``ModuleSpec.cached`` computes when a spec marked with
``_set_fileattr`` has no stored value (ModuleSpec >> cached calls it):

    _get_cached(filename) -> the bytecode path for filename, or None

It is the compatibility layer between ``__loader__`` (the original) and
``__spec__.loader`` (its replacement).  ``_warnings.c`` calls it by importing
this module by name, which is why the DeprecationWarnings it raises are
reported against ``<frozen importlib._bootstrap_external>`` rather than
against the caller.

Kept here, in Python and unedited apart from the import line, because the
rules it encodes are fussier than they look and two of them depend on Python's
own comparison semantics -- ``in`` on a tuple uses ``==``, and the
disagreement test is ``!=`` rather than ``is not``.  Reimplementing it in
Smalltalk would mean reimplementing those too, and getting them subtly wrong.

The rest is what callers outside the import system read here by name:
``_os``, ``_io``, ``_fix_up_module``, ``_get_supported_file_loaders``,
``_install``, ``_write_atomic`` (CPython's py_compile writes a .pyc with it),
and the loader and finder classes, which importlib.machinery defines.
"""

# CPython reaches the built-in module; Grail's warnings IS the implementation.
import warnings as _warnings
# CPython's is the posix module.  Grail has none, so this stands in for it:
# every name but environ is os's, and environ is posix.environ's view of the
# process environment (#3375).
import os as _os_module


class _PosixEnviron:
    """``posix.environ``, which CPython's ``_os.environ`` is: bytes keys and
    bytes values, and the entries os.environ holds, since os.environ stores
    into it.  Grail's os.environ keeps no bytes dict, so this reads through
    to it, encoding as os.fsencode does.  A key that is not bytes is not in
    it, as with CPython's dict (test_case_sensitivity asks for both
    b'PYTHONCASEOK' and 'PYTHONCASEOK')."""

    def __contains__(self, key):
        return (isinstance(key, bytes)
                and _os_module.fsdecode(key) in _os_module.environ)

    def __getitem__(self, key):
        if not isinstance(key, bytes):
            raise KeyError(key)
        return _os_module.fsencode(_os_module.environ[_os_module.fsdecode(key)])

    def get(self, key, default=None):
        try:
            return self[key]
        except KeyError:
            return default

    def __iter__(self):
        return iter([_os_module.fsencode(k) for k in _os_module.environ])

    def __len__(self):
        return len(_os_module.environ)

    def keys(self):
        return list(self)

    def values(self):
        return [self[k] for k in self]

    def items(self):
        return [(k, self[k]) for k in self]

    def __repr__(self):
        return repr(dict(self.items()))


class _Posix:
    """What this module reaches as ``_os``: os's names, and posix's environ."""

    environ = _PosixEnviron()

    def __getattr__(self, name):
        return getattr(_os_module, name)


_os = _Posix()

# CPython's is the built-in module.  _write_atomic opens its file through it,
# and test_util swaps in _pyio to see the writes.
import _io

# A namespace package's __path__ (#2992).  CPython defines the class here;
# Grail's import machinery builds one for every namespace package, so the class
# is Smalltalk, and the importlib package carries it.
from importlib import _NamespacePath


def _bless_my_loader(module_globals):
    """Helper function for _warnings.c

    See GH#97850 for details.
    """
    # 2022-10-06(warsaw): For now, this helper is only used in _warnings.c and
    # that use case only has the module globals.  This function could be
    # extended to accept either that or a module object.  However, in the
    # latter case, it would be better to raise certain exceptions when looking
    # at a module, which should have either a __loader__ or __spec__.loader.
    # For backward compatibility, it is possible that we'll get an empty
    # dictionary for the module globals, and that cannot raise an exception.
    if not isinstance(module_globals, dict):
        return None

    missing = object()
    loader = module_globals.get('__loader__', None)
    spec = module_globals.get('__spec__', missing)

    # The __main__ module of a script or the REPL has __spec__ set to None.
    if spec is None and module_globals.get('__name__') == '__main__':
        return loader

    if loader is None:
        if spec is missing:
            # If working with a module:
            # raise AttributeError('Module globals is missing a __spec__')
            return None
        elif spec is None:
            raise ValueError('Module globals is missing a __spec__.loader')

    spec_loader = getattr(spec, 'loader', missing)

    if spec_loader in (missing, None):
        if loader is None:
            exc = AttributeError if spec_loader is missing else ValueError
            raise exc('Module globals is missing a __spec__.loader')
        _warnings.warn(
            'Module globals is missing a __spec__.loader',
            DeprecationWarning)
        spec_loader = loader

    assert spec_loader is not None
    if loader is not None and loader != spec_loader:
        _warnings.warn(
            'Module globals; __loader__ != __spec__.loader',
            DeprecationWarning)
        return loader

    return spec_loader


# CPython's BYTECODE_SUFFIXES.  Grail's importlib.machinery lists none, since
# it loads no bytecode, but ``spec.cached`` still names the file CPython would
# use, and an origin that IS a bytecode file is its own cached path
# (test_spec's test_cached_sourceless).
_BYTECODE_SUFFIXES = ('.pyc',)


def _get_cached(filename):
    # CPython 3.14.8's, with its two suffix lists and cache_from_source
    # imported here: Grail's live in importlib.machinery and importlib.util.
    from importlib.machinery import SOURCE_SUFFIXES
    from importlib.util import cache_from_source
    if filename.endswith(tuple(SOURCE_SUFFIXES)):
        try:
            return cache_from_source(filename)
        except NotImplementedError:
            pass
    elif filename.endswith(_BYTECODE_SUFFIXES):
        return filename
    else:
        return None


def _write_atomic(path, data, mode=0o666):
    """Best-effort function to write data to a path atomically.
    Be prepared to handle a FileExistsError if concurrent writing of the
    temporary file is attempted."""
    # CPython 3.14.8's.
    # id() is used to generate a pseudo-random filename.
    path_tmp = f'{path}.{id(path)}'
    fd = _os.open(path_tmp,
                  _os.O_EXCL | _os.O_CREAT | _os.O_WRONLY, mode & 0o666)
    try:
        # We first write data to a temporary file, and then use os.replace() to
        # perform an atomic rename.
        with _io.open(fd, 'wb') as file:
            file.write(data)
        _os.replace(path_tmp, path)
    except OSError:
        try:
            _os.unlink(path_tmp)
        except OSError:
            pass
        raise


def _fix_up_module(ns, name, pathname, cpathname=None):
    # CPython 3.14.8's, used by PyImport_ExecCodeModuleObject(), with its
    # loaders and spec_from_file_location imported here: Grail's live in
    # importlib.machinery and importlib.util.
    from importlib.util import spec_from_file_location, _path_abspath
    loader = ns.get('__loader__')
    spec = ns.get('__spec__')
    if not loader:
        if spec:
            loader = spec.loader
        elif pathname == cpathname:
            from importlib.machinery import SourcelessFileLoader
            loader = SourcelessFileLoader(name, pathname)
        else:
            from importlib.machinery import SourceFileLoader
            loader = SourceFileLoader(name, pathname)
    if not spec:
        spec = spec_from_file_location(name, pathname, loader=loader)
        if cpathname:
            spec.cached = _path_abspath(cpathname)
    try:
        ns['__spec__'] = spec
        ns['__loader__'] = loader
        ns['__file__'] = pathname
        ns['__cached__'] = cpathname
    except Exception:
        # Not important enough to report.
        pass


def _get_supported_file_loaders():
    """Returns a list of file-based module loaders.

    Each item is a tuple (loader, suffixes).  CPython's lists its extension,
    source and bytecode loaders; Grail loads source files only (its extension
    modules load natively), so this is importlib.machinery's one pair.
    """
    from importlib.machinery import _LOADER_DETAILS
    return list(_LOADER_DETAILS)


def _install(_bootstrap_module):
    """Install the path-based import components.

    CPython's appends FileFinder's path hook to sys.path_hooks and PathFinder
    to sys.meta_path.  Grail's import system runs its path search itself, and
    sys gives sys.meta_path its PathFinder entry at the list's first read
    (#3091), so those components are always installed; adding them again
    would put a second PathFinder in the list.  So this installs nothing.  CPython also records
    ``_bootstrap_module``; nothing here reads it, and a deployed module would
    commit it.
    """


# The loaders and finders CPython defines here, which Grail's
# importlib.machinery defines (``from importlib._bootstrap_external import
# NamespaceLoader``, test_unittest's test_discovery).  Looked up when first
# asked for, so importing this module -- which the warnings machinery does --
# does not import machinery.
_MACHINERY_NAMES = ('NamespaceLoader', 'SourceFileLoader', 'FileFinder',
                    'PathFinder', 'ExtensionFileLoader',
                    'WindowsRegistryFinder', 'SOURCE_SUFFIXES',
                    'BYTECODE_SUFFIXES', 'EXTENSION_SUFFIXES')


def __getattr__(name):
    if name in _MACHINERY_NAMES:
        import importlib.machinery
        return getattr(importlib.machinery, name)
    raise AttributeError(
        f"module 'importlib._bootstrap_external' has no attribute {name!r}")
