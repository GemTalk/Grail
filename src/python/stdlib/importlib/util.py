# Minimal `importlib.util` Python facade for Grail.  Re-exports the
# few helpers Jinja2 / Werkzeug touch from the parent ``importlib``
# package, which is itself a stub over Grail's Smalltalk loader.

import _imp
import sys
import types

# ModuleSpec itself is not imported: CPython's importlib.util has no such
# name, and test_importlib's check of __all__ counts it (#3286).
from . import spec_from_loader, _ModuleSpec, _Loader
# find_spec below calls the package's own, which Grail's import machinery
# uses too.
import importlib as _importlib
# pyclbr reads a module by it, as CPython's importlib.util re-exports it.
from . import _find_spec_from_path
from . import _resolve_name
# spec_from_file_location picks this loader for a source file, as
# CPython's does; test_importlib reads it from that function's globals.
# The suffixes are private here: CPython's importlib.util has no
# SOURCE_SUFFIXES, and test_importlib's check of __all__ counts every public
# name.
from .machinery import SOURCE_SUFFIXES as _SOURCE_SUFFIXES, SourceFileLoader
# LazyLoader's base, and in __all__, as in CPython (there from importlib._abc,
# which Grail's importlib.abc is).
from .abc import Loader


# CPython 3.14's bytecode magic, made from _imp's token as CPython's
# _bootstrap_external makes it.  Grail writes no bytecode; pytest writes this
# into its assertion-rewrite cache headers, and only compares it with itself.
MAGIC_NUMBER = _imp.pyc_magic_number_token.to_bytes(4, 'little')


_POPULATE = object()


def spec_from_file_location(name, location=None, *, loader=None,
                            submodule_search_locations=_POPULATE):
    """A spec for a module at ``location``, as CPython builds it: the caller's
    ``loader`` is KEPT (pytest's assertion-rewriting hook passes itself, and
    must be the one asked to exec the module), and a package's search
    locations default to the file's directory when the loader says it is
    one.

    The location is CPython's: made absolute, and with none given, the
    loader's ``get_filename(name)`` or else ``'<unknown>'``.  With no loader,
    a source file gets a SourceFileLoader, as in CPython, and anything else
    no spec.  It got Grail's ``_Loader``, which has no name, and
    test_importlib reads the class this function uses from its globals."""
    import os
    if location is None:
        # The caller may simply want a partially populated location-
        # oriented spec.  So we set the location to a bogus value and
        # fill in as much as we can.
        location = '<unknown>'
        if hasattr(loader, 'get_filename'):
            # ExecutionLoader
            try:
                location = loader.get_filename(name)
            except ImportError:
                pass
    else:
        location = os.fspath(location)
        try:
            location = _path_abspath(location)
        except OSError:
            pass
    if loader is None:
        # CPython picks a loader by the location's suffix and answers None
        # when none takes it -- no location at all, or ``spam.eggs''.
        if not location.endswith(tuple(_SOURCE_SUFFIXES)):
            return None
        loader = SourceFileLoader(name, location)
    if submodule_search_locations is _POPULATE:
        is_package = getattr(loader, 'is_package', None)
        search = None
        if is_package is not None:
            try:
                if is_package(name):
                    search = []
            except ImportError:
                pass
    else:
        search = submodule_search_locations
    if search == [] and location:
        search.append(_path_split(location)[0])
    spec = _ModuleSpec(name, loader, location, search)
    # CPython marks every spec it builds here, which is what makes ``cached''
    # derive the bytecode path from the origin (ModuleSpec >> cached).
    spec._set_fileattr = True
    return spec


def module_from_spec(spec):
    """A new module for ``spec'', CPython's: the loader's ``create_module''
    makes it when it will (None means the default module), and a loader that
    has ``exec_module'' without ``create_module'' is refused.  The module gets
    the spec's attributes but is NOT executed and NOT entered in sys.modules
    -- the caller runs ``spec.loader.exec_module(module)''."""
    module = None
    if hasattr(spec.loader, 'create_module'):
        module = spec.loader.create_module(spec)
    elif hasattr(spec.loader, 'exec_module'):
        raise ImportError('loaders that define exec_module() '
                          'must also define create_module()')
    if module is None:
        import types
        module = types.ModuleType(spec.name)
    _init_module_attrs(spec, module)
    return module


def _init_module_attrs(spec, module, *, override=False):
    # CPython's _bootstrap._init_module_attrs.  ``override`` (importlib._bootstrap's
    # _exec, a reload) sets every attribute; without it only the missing ones.
    if override or getattr(module, '__name__', None) is None:
        try:
            module.__name__ = spec.name
        except AttributeError:
            pass
    if override or getattr(module, '__loader__', None) is None:
        loader = spec.loader
        if loader is None and spec.submodule_search_locations is not None:
            # A namespace package's spec: CPython's "backward compatibility
            # hack" gives it a NamespaceLoader, as the import system does
            # (importlib >> ___namespaceLoaderFor___:path:).
            from .machinery import NamespaceLoader
            loader = NamespaceLoader(spec.name, spec.submodule_search_locations,
                                     None)
            spec.loader = loader
            module.__file__ = None
        try:
            module.__loader__ = loader
        except AttributeError:
            pass
    if override or getattr(module, '__package__', None) is None:
        try:
            module.__package__ = spec.parent
        except AttributeError:
            pass
    try:
        module.__spec__ = spec
    except AttributeError:
        pass
    if override or getattr(module, '__path__', None) is None:
        if spec.submodule_search_locations is not None:
            try:
                module.__path__ = spec.submodule_search_locations
            except AttributeError:
                pass
    if spec.has_location:
        if override or getattr(module, '__file__', None) is None:
            try:
                module.__file__ = spec.origin
            except AttributeError:
                pass
        if override or getattr(module, '__cached__', None) is None:
            if spec.cached is not None:
                try:
                    module.__cached__ = spec.cached
                except AttributeError:
                    pass
    return module


# CPython's _bootstrap_external path arithmetic, POSIX branch: Grail runs only
# where '/' is the one separator.  Not os.path's: _path_split('/x.py') answers
# ('', 'x.py') where os.path.split answers ('/', 'x.py'), and the cache paths
# below are CPython's only if the arithmetic is.
_PATH_SEPARATORS = '/'
_PYCACHE = '__pycache__'
_OPT = 'opt-'


def _path_join(*path_parts):
    return '/'.join([part.rstrip(_PATH_SEPARATORS)
                     for part in path_parts if part])


def _path_split(path):
    i = max(path.rfind(p) for p in _PATH_SEPARATORS)
    if i < 0:
        return '', path
    return path[:i], path[i + 1:]


def _path_abspath(path):
    import os
    if not path.startswith(_PATH_SEPARATORS):
        for sep in _PATH_SEPARATORS:
            path = path.removeprefix(f'.{sep}')
        return _path_join(os.getcwd(), path)
    return path


def cache_from_source(path, debug_override=None, *, optimization=None):
    """The bytecode-cache path CPython would use for a source file.

    Grail never writes bytecode caches -- modules are compiled straight to
    GemStone methods -- so nothing here reads or creates the file.  The function
    exists because callers ask it for the SHAPE of the path rather than for a
    file: test_reprlib's _check_path_limitations calls
    ``cache_from_source("x.py")`` purely to measure how much longer the cached
    path is than the source path, and without it five LongReprTest cases died at
    setup with AttributeError before reaching anything they were written to test.

    CPython 3.14.8's, so the path it reports is the one CPython would report,
    sys.pycache_prefix and the deprecated debug_override included.  Answering
    something shorter would silently weaken the Windows path-limit guard that
    calls it.
    """
    import os
    import sys

    if debug_override is not None:
        import warnings
        warnings.warn('the debug_override parameter is deprecated; use '
                      "'optimization' instead", DeprecationWarning)
        if optimization is not None:
            message = 'debug_override or optimization must be set to None'
            raise TypeError(message)
        optimization = '' if debug_override else 1
    path = os.fspath(path)
    head, tail = _path_split(path)
    base, sep, rest = tail.rpartition('.')
    tag = sys.implementation.cache_tag
    if tag is None:
        raise NotImplementedError('sys.implementation.cache_tag is None')
    almost_filename = ''.join([(base if base else rest), sep, tag])
    if optimization is None:
        if sys.flags.optimize == 0:
            optimization = ''
        else:
            optimization = sys.flags.optimize
    optimization = str(optimization)
    if optimization != '':
        if not optimization.isalnum():
            raise ValueError(f'{optimization!r} is not alphanumeric')
        almost_filename = f'{almost_filename}.{_OPT}{optimization}'
    filename = almost_filename + '.pyc'
    if sys.pycache_prefix is not None:
        # An absolute path, made root-relative, so that two foo/bar.py files
        # imported from different directories do not share a cache file.
        head = _path_abspath(head)
        return _path_join(
            sys.pycache_prefix,
            head.lstrip(_PATH_SEPARATORS),
            filename,
        )
    return _path_join(head, _PYCACHE, filename)


def source_from_cache(path):
    """The source path for a PEP 3147/488 bytecode path: CPython 3.14.8's.

    Pure path arithmetic like cache_from_source -- the .pyc need not exist,
    and under Grail never does.  ValueError for a path not in that format;
    NotImplementedError when sys.implementation.cache_tag is None.
    """
    import os
    import sys

    if sys.implementation.cache_tag is None:
        raise NotImplementedError('sys.implementation.cache_tag is None')
    path = os.fspath(path)
    head, pycache_filename = _path_split(path)
    found_in_pycache_prefix = False
    if sys.pycache_prefix is not None:
        stripped_path = sys.pycache_prefix.rstrip(_PATH_SEPARATORS)
        if head.startswith(stripped_path + '/'):
            head = head[len(stripped_path):]
            found_in_pycache_prefix = True
    if not found_in_pycache_prefix:
        head, pycache = _path_split(head)
        if pycache != _PYCACHE:
            raise ValueError(f'{_PYCACHE} not bottom-level directory in '
                             f'{path!r}')
    dot_count = pycache_filename.count('.')
    if dot_count not in {2, 3}:
        raise ValueError(f'expected only 2 or 3 dots in {pycache_filename!r}')
    elif dot_count == 3:
        optimization = pycache_filename.rsplit('.', 2)[-2]
        if not optimization.startswith(_OPT):
            raise ValueError("optimization portion of filename does not start "
                             f"with {_OPT!r}")
        opt_level = optimization[len(_OPT):]
        if not opt_level.isalnum():
            raise ValueError(f"optimization level {optimization!r} is not an "
                             "alphanumeric value")
    base_filename = pycache_filename.partition('.')[0]
    return _path_join(head, base_filename + '.py')


def decode_source(source_bytes):
    """Decode bytes representing source code and return the string.

    Universal newline support is used in the decoding.
    """
    import io
    import tokenize
    source_bytes_readline = io.BytesIO(source_bytes).readline
    encoding = tokenize.detect_encoding(source_bytes_readline)
    newline_decoder = io.IncrementalNewlineDecoder(None, True)
    return newline_decoder.decode(source_bytes.decode(encoding[0]))


def resolve_name(name, package):
    """Resolve a relative module name to an absolute one."""
    if not name.startswith('.'):
        return name
    elif not package:
        raise ImportError(f'no package specified for {repr(name)} '
                          '(required for relative module names)')
    level = 0
    for character in name:
        if character != '.':
            break
        level += 1
    return _resolve_name(name[level:], package, level)


def find_spec(name, package=None):
    """Return the spec for the specified module.

    First, sys.modules is checked to see if the module was already imported. If
    so, then sys.modules[name].__spec__ is returned. If that happens to be
    set to None, then ValueError is raised. If the module is not in
    sys.modules, then sys.meta_path is searched for a suitable spec with the
    value of 'path' given to the finders. None is returned if no spec could
    be found.

    If the name is for submodule (contains a dot), the parent module is
    automatically imported.

    The name and package arguments work the same as importlib.import_module().
    In other words, relative module names (with leading dots) work.

    """
    # GRAIL: the search is importlib's own find_spec, which Grail's import
    # machinery calls too.  This function is CPython's public one, defined
    # here with CPython's signature: re-exporting importlib's made its
    # __module__ 'importlib', and test_importlib's check of __all__ did not
    # count it as util's (#3286).
    return _importlib.find_spec(name, package)


_MASK64 = 0xFFFFFFFFFFFFFFFF


def _rotl64(x, b):
    return ((x << b) | (x >> (64 - b))) & _MASK64


def _siphash13(k0, k1, data):
    """SipHash-1-3 of ``data`` under the key (k0, k1), as a 64-bit int.

    CPython's _Py_KeyedHash (Python/pyhash.c), which source_hash calls with
    k1 = 0: one compression round per 8-byte block, three finalization
    rounds, little-endian throughout.
    """
    v0 = k0 ^ 0x736f6d6570736575
    v1 = k1 ^ 0x646f72616e646f6d
    v2 = k0 ^ 0x6c7967656e657261
    v3 = k1 ^ 0x7465646279746573

    def sipround():
        nonlocal v0, v1, v2, v3
        v0 = (v0 + v1) & _MASK64
        v1 = _rotl64(v1, 13) ^ v0
        v0 = _rotl64(v0, 32)
        v2 = (v2 + v3) & _MASK64
        v3 = _rotl64(v3, 16) ^ v2
        v0 = (v0 + v3) & _MASK64
        v3 = _rotl64(v3, 21) ^ v0
        v2 = (v2 + v1) & _MASK64
        v1 = _rotl64(v1, 17) ^ v2
        v2 = _rotl64(v2, 32)

    n = len(data)
    end = n - n % 8
    for i in range(0, end, 8):
        m = int.from_bytes(data[i:i + 8], 'little')
        v3 ^= m
        sipround()
        v0 ^= m
    last = ((n & 0xFF) << 56) | int.from_bytes(data[end:], 'little')
    v3 ^= last
    sipround()
    v0 ^= last
    v2 ^= 0xFF
    sipround()
    sipround()
    sipround()
    return v0 ^ v1 ^ v2 ^ v3


def source_hash(source_bytes):
    """The 8-byte hash CPython writes into a hash-based .pyc for this source.

    SipHash-1-3 keyed with the magic number, as CPython's _imp.source_hash
    computes it, so the bytes match CPython's for the same source.  Grail
    writes no bytecode; pytest 9.2's assertion rewriting calls this, and
    without it pytest could not load its plugins at all (issue #2299).
    """
    try:
        data = memoryview(source_bytes).tobytes()
    except TypeError:
        raise TypeError('a bytes-like object is required, not %r'
                        % type(source_bytes).__name__) from None
    key = int.from_bytes(MAGIC_NUMBER, 'little')
    return _siphash13(key, 0, data).to_bytes(8, 'little')


class _LazyModule(types.ModuleType):

    """A subclass of the module type which triggers loading upon attribute access.

    CPython 3.14.8's, but for how it stops: CPython's, once loaded, sets the
    module's class back to the one it had, so this method is never called on
    it again.  Grail cannot change the class of an object that is ``self``
    in a running method, which the module is here (GemStone's
    rtErrCantBecomeSelfOnStack, #2878).  So a Grail module keeps this class
    once loaded, notes in its loader_state that it is, and every later
    attribute read is answered by the class it had.  The difference shows in
    ``type(module)``, and in the cost of each read."""

    def __getattribute__(self, attr):
        """Trigger the load of the module and return the attribute."""
        __spec__ = object.__getattribute__(self, '__spec__')
        loader_state = __spec__.loader_state
        # GRAIL: CPython names this local __class__, which a Grail method
        # cannot bind (#3282).
        module_class = loader_state['__class__']
        # GRAIL: loaded already, CPython's swapped class.
        if loader_state['is_loaded']:
            return module_class.__getattribute__(self, attr)
        with loader_state['lock']:
            # Only the first thread to get the lock should trigger the load
            # and reset the module's class. The rest can now getattr().
            if not loader_state['is_loaded']:
                # Reentrant calls from the same thread must be allowed to proceed without
                # triggering the load again.
                # exec_module() and self-referential imports are the primary ways this can
                # happen, but in any case we must return something to avoid deadlock.
                if loader_state['is_loading']:
                    return module_class.__getattribute__(self, attr)
                loader_state['is_loading'] = True

                __dict__ = module_class.__getattribute__(self, '__dict__')

                # All module metadata must be gathered from __spec__ in order to avoid
                # using mutated values.
                # Get the original name to make sure no object substitution occurred
                # in sys.modules.
                original_name = __spec__.name
                # Figure out exactly what attributes were mutated between the creation
                # of the module and now.
                attrs_then = loader_state['__dict__']
                attrs_now = __dict__
                attrs_updated = {}
                for key, value in attrs_now.items():
                    # Code that set an attribute may have kept a reference to the
                    # assigned object, making identity more important than equality.
                    if key not in attrs_then:
                        attrs_updated[key] = value
                    elif id(attrs_now[key]) != id(attrs_then[key]):
                        attrs_updated[key] = value
                __spec__.loader.exec_module(self)
                # If exec_module() was used directly there is no guarantee the module
                # object was put into sys.modules.
                if original_name in sys.modules:
                    if id(self) != id(sys.modules[original_name]):
                        raise ValueError(f"module object for {original_name!r} "
                                          "substituted in sys.modules during a lazy "
                                          "load")
                # Update after loading since that's what would happen in an eager
                # loading situation.
                __dict__.update(attrs_updated)
                # GRAIL: where CPython sets the module's class back.
                loader_state['is_loaded'] = True

        return module_class.__getattribute__(self, attr)

    def __delattr__(self, attr):
        """Trigger the load and then perform the deletion."""
        # GRAIL: the module is still a _LazyModule once loaded, so delattr()
        # would come back here; delete through the class it had.  Once
        # loaded, that class is all CPython's deletion reaches.
        loader_state = object.__getattribute__(self, '__spec__').loader_state
        if not loader_state['is_loaded']:
            # To trigger the load and raise an exception if the attribute
            # doesn't exist.
            self.__getattribute__(attr)
        loader_state['__class__'].__delattr__(self, attr)


class LazyLoader(Loader):

    """A loader that creates a module which defers loading until attribute access."""

    @staticmethod
    def __check_eager_loader(loader):
        if not hasattr(loader, 'exec_module'):
            raise TypeError('loader must define exec_module()')

    @classmethod
    def factory(cls, loader):
        """Construct a callable which returns the eager loader made lazy."""
        cls.__check_eager_loader(loader)
        return lambda *args, **kwargs: cls(loader(*args, **kwargs))

    def __init__(self, loader):
        self.__check_eager_loader(loader)
        self.loader = loader

    def create_module(self, spec):
        return self.loader.create_module(spec)

    def exec_module(self, module):
        """Make the module load lazily."""
        # Threading is only needed for lazy loading, and importlib.util can
        # be pulled in at interpreter startup, so defer until needed.
        import threading
        module.__spec__.loader = self.loader
        module.__loader__ = self.loader
        # Don't need to worry about deep-copying as trying to set an attribute
        # on an object would have triggered the load,
        # e.g. ``module.__spec__.loader = None`` would trigger a load from
        # trying to access module.__spec__.
        loader_state = {}
        loader_state['__dict__'] = module.__dict__.copy()
        loader_state['__class__'] = module.__class__
        loader_state['lock'] = threading.RLock()
        loader_state['is_loading'] = False
        # GRAIL: see _LazyModule.
        loader_state['is_loaded'] = False
        module.__spec__.loader_state = loader_state
        module.__class__ = _LazyModule


__all__ = ['LazyLoader', 'Loader', 'MAGIC_NUMBER',
           'cache_from_source', 'decode_source', 'find_spec',
           'module_from_spec', 'resolve_name', 'source_from_cache',
           'source_hash', 'spec_from_file_location', 'spec_from_loader']
