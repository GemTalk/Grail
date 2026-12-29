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
CPython's .pyc helpers (``MAGIC_NUMBER``, ``_classify_pyc``,
``_compile_bytecode``, ``_code_to_timestamp_pyc``, ...), and the loader and
finder classes, which importlib.machinery defines.  ``SourceLoader`` is
CPython's, and so is the bytecode cache its get_code reads and writes; it is
importlib.abc.SourceLoader's base, and SourceFileLoader's get_code and
source_to_code are its functions.  Grail's import compiles a module's source
itself and never calls them.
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


# CPython's BYTECODE_SUFFIXES, importlib.machinery's list as a tuple: an
# origin that IS a bytecode file is its own cached path (test_spec's
# test_cached_sourceless).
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


# The .pyc helpers, CPython 3.14.8's.  A Grail .pyc has CPython's 16-byte
# header and CPython's magic number; what follows is marshal.dumps(code),
# which for Grail is the code object's source (PyCode >>
# ___grailMarshalState___).  sys.implementation.cache_tag is 'grail-314', so
# Grail's __pycache__ files never take the name of CPython's.
#
# GRAIL: marshal, _imp and _bootstrap are imported where they are used, and
# MAGIC_NUMBER is computed when first asked for (__getattr__ below), because
# the warnings machinery imports this module and _imp imports threading.

_code_type = type(_write_atomic.__code__)


def _magic_number():
    import _imp
    return _imp.pyc_magic_number_token.to_bytes(4, 'little')


def _pack_uint32(x):
    """Convert a 32-bit integer to little-endian."""
    return (int(x) & 0xFFFFFFFF).to_bytes(4, 'little')


def _unpack_uint64(data):
    """Convert 8 bytes in little-endian to an integer."""
    assert len(data) == 8
    return int.from_bytes(data, 'little')

def _unpack_uint32(data):
    """Convert 4 bytes in little-endian to an integer."""
    assert len(data) == 4
    return int.from_bytes(data, 'little')

def _unpack_uint16(data):
    """Convert 2 bytes in little-endian to an integer."""
    assert len(data) == 2
    return int.from_bytes(data, 'little')


def _classify_pyc(data, name, exc_details):
    """Perform basic validity checking of a pyc header and return the flags field,
    which determines how the pyc should be further validated against the source.

    *data* is the contents of the pyc file. (Only the first 16 bytes are
    required, though.)

    *name* is the name of the module being imported. It is used for logging.

    *exc_details* is a dictionary passed to ImportError if it raised for
    improved debugging.

    ImportError is raised when the magic number is incorrect or when the flags
    field is invalid. EOFError is raised when the data is found to be truncated.

    """
    from importlib import _bootstrap
    magic = data[:4]
    if magic != _magic_number():
        message = f'bad magic number in {name!r}: {magic!r}'
        _bootstrap._verbose_message('{}', message)
        raise ImportError(message, **exc_details)
    if len(data) < 16:
        message = f'reached EOF while reading pyc header of {name!r}'
        _bootstrap._verbose_message('{}', message)
        raise EOFError(message)
    flags = _unpack_uint32(data[4:8])
    # Only the first two flags are defined.
    if flags & ~0b11:
        message = f'invalid flags {flags!r} in {name!r}'
        raise ImportError(message, **exc_details)
    return flags


def _validate_timestamp_pyc(data, source_mtime, source_size, name,
                            exc_details):
    """Validate a pyc against the source last-modified time.

    *data* is the contents of the pyc file. (Only the first 16 bytes are
    required.)

    *source_mtime* is the last modified timestamp of the source file.

    *source_size* is None or the size of the source file in bytes.

    *name* is the name of the module being imported. It is used for logging.

    *exc_details* is a dictionary passed to ImportError if it raised for
    improved debugging.

    An ImportError is raised if the bytecode is stale.

    """
    from importlib import _bootstrap
    if _unpack_uint32(data[8:12]) != (source_mtime & 0xFFFFFFFF):
        message = f'bytecode is stale for {name!r}'
        _bootstrap._verbose_message('{}', message)
        raise ImportError(message, **exc_details)
    if (source_size is not None and
        _unpack_uint32(data[12:16]) != (source_size & 0xFFFFFFFF)):
        raise ImportError(f'bytecode is stale for {name!r}', **exc_details)


def _validate_hash_pyc(data, source_hash, name, exc_details):
    """Validate a hash-based pyc by checking the real source hash against the one in
    the pyc header.

    *data* is the contents of the pyc file. (Only the first 16 bytes are
    required.)

    *source_hash* is the importlib.util.source_hash() of the source file.

    *name* is the name of the module being imported. It is used for logging.

    *exc_details* is a dictionary passed to ImportError if it raised for
    improved debugging.

    An ImportError is raised if the bytecode is stale.

    """
    if data[8:16] != source_hash:
        raise ImportError(
            f'hash in bytecode doesn\'t match hash of source {name!r}',
            **exc_details,
        )


def _compile_bytecode(data, name=None, bytecode_path=None, source_path=None):
    """Compile bytecode as found in a pyc."""
    import marshal
    import _imp
    from importlib import _bootstrap
    code = marshal.loads(data)
    if isinstance(code, _code_type):
        _bootstrap._verbose_message('code object from {!r}', bytecode_path)
        if source_path is not None:
            _imp._fix_co_filename(code, source_path)
        return code
    else:
        raise ImportError(f'Non-code object in {bytecode_path!r}',
                          name=name, path=bytecode_path)


def _code_to_timestamp_pyc(code, mtime=0, source_size=0):
    "Produce the data for a timestamp-based pyc."
    import marshal
    data = bytearray(_magic_number())
    data.extend(_pack_uint32(0))
    data.extend(_pack_uint32(mtime))
    data.extend(_pack_uint32(source_size))
    data.extend(marshal.dumps(code))
    return data


def _code_to_hash_pyc(code, source_hash, checked=True):
    "Produce the data for a hash-based pyc."
    import marshal
    data = bytearray(_magic_number())
    flags = 0b1 | checked << 1
    data.extend(_pack_uint32(flags))
    assert len(source_hash) == 8
    data.extend(source_hash)
    data.extend(marshal.dumps(code))
    return data


# The source loaders: CPython 3.14.8's path helpers, for POSIX, which is all
# Grail runs on, then SourceLoader, whose get_code reads a module's .pyc when
# it is current and writes one after compiling the source.

path_separators = '/'
path_sep = '/'
path_sep_tuple = ('/',)


def _path_join(*path_parts):
    """Replacement for os.path.join()."""
    return path_sep.join([part.rstrip(path_separators)
                          for part in path_parts if part])


def _path_split(path):
    """Replacement for os.path.split()."""
    i = max(path.rfind(p) for p in path_separators)
    if i < 0:
        return '', path
    return path[:i], path[i + 1:]


def _path_stat(path):
    """Stat the path.

    Made a separate function to make it easier to override in experiments
    (e.g. cache stat results).

    """
    return _os.stat(path)


def _path_is_mode_type(path, mode):
    """Test whether the path is the specified mode type."""
    try:
        stat_info = _path_stat(path)
    except OSError:
        return False
    return (stat_info.st_mode & 0o170000) == mode


def _path_isfile(path):
    """Replacement for os.path.isfile."""
    return _path_is_mode_type(path, 0o100000)


def _path_isdir(path):
    """Replacement for os.path.isdir."""
    if not path:
        path = _os.getcwd()
    return _path_is_mode_type(path, 0o040000)


def _get_sourcefile(bytecode_path):
    """Convert a bytecode file path to a source path (if possible).

    This function exists purely for backwards-compatibility for
    PyImport_ExecCodeModuleWithFilenames() in the C API.

    """
    # CPython 3.14.8's, with source_from_cache imported here: Grail's lives in
    # importlib.util (test_import's test_get_sourcefile).
    from importlib.util import source_from_cache
    if len(bytecode_path) == 0:
        return None
    rest, _, extension = bytecode_path.rpartition('.')
    if not rest or extension.lower()[-3:-1] != 'py':
        return bytecode_path
    try:
        source_path = source_from_cache(bytecode_path)
    except (NotImplementedError, ValueError):
        source_path = bytecode_path[:-1]
    return source_path if _path_isfile(source_path) else bytecode_path


def _calc_mode(path):
    """Calculate the mode permissions for a bytecode file."""
    try:
        mode = _path_stat(path).st_mode
    except OSError:
        mode = 0o666
    # We always ensure write access so we can update cached files
    # later even when the source files are read-only on Windows (#6074)
    mode |= 0o200
    return mode


class SourceLoader:

    # CPython 3.14.8's, without its base _LoaderBasics: importlib.abc's
    # InspectLoader has exec_module and load_module, and Grail's
    # SourceFileLoader (PySourceFileLoader) its own.  importlib.abc.SourceLoader
    # inherits this class, as CPython's does, and SourceFileLoader's get_code
    # and source_to_code are its functions (PySourceFileLoader.extension.st).
    #
    # GRAIL: _imp, _bootstrap, cache_from_source and decode_source are
    # imported where they are used (see the .pyc helpers above).

    def path_mtime(self, path):
        """Optional method that returns the modification time (an int) for the
        specified path (a str).

        Raises OSError when the path cannot be handled.
        """
        raise OSError

    def path_stats(self, path):
        """Optional method returning a metadata dict for the specified
        path (a str).

        Possible keys:
        - 'mtime' (mandatory) is the numeric timestamp of last source
          code modification;
        - 'size' (optional) is the size in bytes of the source code.

        Implementing this method allows the loader to read bytecode files.
        Raises OSError when the path cannot be handled.
        """
        return {'mtime': self.path_mtime(path)}

    def _cache_bytecode(self, source_path, cache_path, data):
        """Optional method which writes data (bytes) to a file path (a str).

        Implementing this method allows for the writing of bytecode files.

        The source path is needed in order to correctly transfer permissions
        """
        # For backwards compatibility, we delegate to set_data()
        return self.set_data(cache_path, data)

    def set_data(self, path, data):
        """Optional method which writes data (bytes) to a file path (a str).

        Implementing this method allows for the writing of bytecode files.
        """


    def get_source(self, fullname):
        """Concrete implementation of InspectLoader.get_source."""
        from importlib.util import decode_source
        path = self.get_filename(fullname)
        try:
            source_bytes = self.get_data(path)
        except OSError as exc:
            raise ImportError('source not available through get_data()',
                              name=fullname) from exc
        return decode_source(source_bytes)

    def source_to_code(self, data, path, *, _optimize=-1):
        """Return the code object compiled from source.

        The 'data' argument can be any object type that compile() supports.
        """
        from importlib import _bootstrap
        return _bootstrap._call_with_frames_removed(compile, data, path, 'exec',
                                        dont_inherit=True, optimize=_optimize)

    def get_code(self, fullname):
        """Concrete implementation of InspectLoader.get_code.

        Reading of bytecode requires path_stats to be implemented. To write
        bytecode, set_data must also be implemented.

        """
        import sys
        import _imp
        from importlib import _bootstrap
        from importlib.util import cache_from_source
        source_path = self.get_filename(fullname)
        source_mtime = None
        source_bytes = None
        source_hash = None
        hash_based = False
        check_source = True
        try:
            bytecode_path = cache_from_source(source_path)
        except NotImplementedError:
            bytecode_path = None
        else:
            try:
                st = self.path_stats(source_path)
            except OSError:
                pass
            else:
                source_mtime = int(st['mtime'])
                try:
                    data = self.get_data(bytecode_path)
                except OSError:
                    pass
                else:
                    exc_details = {
                        'name': fullname,
                        'path': bytecode_path,
                    }
                    try:
                        flags = _classify_pyc(data, fullname, exc_details)
                        bytes_data = memoryview(data)[16:]
                        hash_based = flags & 0b1 != 0
                        if hash_based:
                            check_source = flags & 0b10 != 0
                            if (_imp.check_hash_based_pycs != 'never' and
                                (check_source or
                                 _imp.check_hash_based_pycs == 'always')):
                                source_bytes = self.get_data(source_path)
                                source_hash = _imp.source_hash(
                                    _imp.pyc_magic_number_token,
                                    source_bytes,
                                )
                                _validate_hash_pyc(data, source_hash, fullname,
                                                   exc_details)
                        else:
                            _validate_timestamp_pyc(
                                data,
                                source_mtime,
                                st['size'],
                                fullname,
                                exc_details,
                            )
                    except (ImportError, EOFError):
                        pass
                    else:
                        _bootstrap._verbose_message('{} matches {}', bytecode_path,
                                                    source_path)
                        return _compile_bytecode(bytes_data, name=fullname,
                                                 bytecode_path=bytecode_path,
                                                 source_path=source_path)
        if source_bytes is None:
            source_bytes = self.get_data(source_path)
        code_object = self.source_to_code(source_bytes, source_path)
        _bootstrap._verbose_message('code object from {}', source_path)
        if (not sys.dont_write_bytecode and bytecode_path is not None and
                source_mtime is not None):
            if hash_based:
                if source_hash is None:
                    source_hash = _imp.source_hash(_imp.pyc_magic_number_token,
                                                   source_bytes)
                data = _code_to_hash_pyc(code_object, source_hash, check_source)
            else:
                data = _code_to_timestamp_pyc(code_object, source_mtime,
                                              len(source_bytes))
            try:
                self._cache_bytecode(source_path, bytecode_path, data)
            except NotImplementedError:
                pass
        return code_object


class _SourceFileLoaderMethods:

    # CPython 3.14.8's SourceFileLoader's own methods, which read and write the
    # file system.  Grail's SourceFileLoader is the import's own class
    # (importlib.machinery), and its path_stats, _cache_bytecode and set_data
    # are these functions (PySourceFileLoader.extension.st).

    def path_stats(self, path):
        """Return the metadata for the path."""
        st = _path_stat(path)
        return {'mtime': st.st_mtime, 'size': st.st_size}

    def _cache_bytecode(self, source_path, bytecode_path, data):
        # Adapt between the two APIs
        mode = _calc_mode(source_path)
        return self.set_data(bytecode_path, data, _mode=mode)

    def set_data(self, path, data, *, _mode=0o666):
        """Write bytes data to a file."""
        from importlib import _bootstrap
        parent, filename = _path_split(path)
        path_parts = []
        # Figure out what directories are missing.
        while parent and not _path_isdir(parent):
            parent, part = _path_split(parent)
            path_parts.append(part)
        # Create needed directories.
        for part in reversed(path_parts):
            parent = _path_join(parent, part)
            try:
                _os.mkdir(parent)
            except FileExistsError:
                # Probably another Python process already created the dir.
                continue
            except OSError as exc:
                # Could be a permission error, read-only filesystem: just forget
                # about writing the data.
                _bootstrap._verbose_message('could not create {!r}: {!r}',
                                            parent, exc)
                return
        try:
            _write_atomic(path, data, _mode)
            _bootstrap._verbose_message('created {!r}', path)
        except OSError as exc:
            # Same as above: just don't write the bytecode.
            _bootstrap._verbose_message('could not create {!r}: {!r}', path,
                                        exc)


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
    source and bytecode loaders; Grail's extension modules load natively, so
    this is importlib.machinery's source and bytecode pairs.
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
_MACHINERY_NAMES = ('NamespaceLoader', 'SourceFileLoader',
                    'SourcelessFileLoader', 'FileFinder',
                    'PathFinder', 'ExtensionFileLoader', 'AppleFrameworkLoader',
                    'WindowsRegistryFinder', 'SOURCE_SUFFIXES',
                    'BYTECODE_SUFFIXES', 'EXTENSION_SUFFIXES')


def __getattr__(name):
    if name in _MACHINERY_NAMES:
        import importlib.machinery
        return getattr(importlib.machinery, name)
    # CPython's module constants, computed when first asked for (see the .pyc
    # helpers above).
    if name == 'MAGIC_NUMBER':
        return _magic_number()
    if name == '_RAW_MAGIC_NUMBER':
        return int.from_bytes(_magic_number(), 'little')
    raise AttributeError(
        f"module 'importlib._bootstrap_external' has no attribute {name!r}")
