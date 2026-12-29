"""(Extremely) low-level import machinery bits as used by importlib."""

# GRAIL: CPython's _imp is a C module.  This is Grail's, in Python, answering
# from what Grail's import system knows.  importlib._bootstrap's BuiltinImporter
# and FrozenImporter are CPython's code over it.
#
#   * A built-in module is a name in sys.builtin_module_names: a module Grail
#     implements in Smalltalk and makes without a file.  create_builtin answers
#     the module itself, one object per session, as CPython's single-phase
#     built-ins are.
#   * Grail freezes nothing of its own, but answers for CPython's frozen
#     bootstrap names and its frozen TEST modules (__hello__, __phello__, ...),
#     compiling each from the source CPython froze it from: see "Frozen
#     modules" below.  Any other name is not frozen.
#   * Extension modules load through Grail's CPython shim (create_dynamic).
#     extension_suffixes answers importlib.machinery.EXTENSION_SUFFIXES, which
#     is empty: see the note there.
#   * The import lock is a per-session RLock.  Grail's import system takes no
#     global lock, so holding it keeps no import out.
#
# Every function takes its arguments as CPython's does, positional-only where
# CPython's are.

import sys
import threading as _threading

from _grail_session import SessionDict as _GrailSessionDict

# CPython 3.14's bytecode magic, 3627, and the b'\r\n' after it, read as one
# little-endian int.  importlib.util.MAGIC_NUMBER is made from it, as
# _bootstrap_external's is in CPython; this used to import that instead, and
# importlib.machinery imports this module and util imports machinery, so a
# session that built either first met the other half-built.
pyc_magic_number_token = 3627 | ord('\r') << 16 | ord('\n') << 24

check_hash_based_pycs = 'default'


# Built-in modules ############################################################

def is_builtin(name, /):
    """Returns True if the module name corresponds to a built-in module."""
    if name not in sys.builtin_module_names:
        return 0
    # CPython answers -1 for the two it cannot initialize a second time.
    if name in ('sys', 'builtins'):
        return -1
    return 1


def create_builtin(spec, /):
    """Create an extension module."""
    name = spec.name
    if name not in sys.builtin_module_names:
        return None
    module = sys.modules.get(name)
    if module is None:
        __import__(name)
        module = sys.modules[name]
    return module


def exec_builtin(mod, /):
    """Initialize a built-in module."""
    return 0


# Frozen modules ##############################################################
#
# CPython freezes some modules into the interpreter (Python/frozen.c): the
# import system's bootstrap, part of its stdlib, and a family of TEST modules,
# __hello__ and __phello__ under several names, that test_importlib's frozen
# tests load through FrozenImporter.  Grail freezes nothing, but it answers for
# the bootstrap names and the test family as CPython 3.14 does, so
# FrozenImporter -- CPython's code -- finds and loads them.  A module's code is
# compiled from the stdlib source CPython froze it from (the test family's
# files are vendored from CPython 3.14.8), under CPython's '<frozen ...>'
# filename.  __hello_only__ is frozen from Tools/freeze/flag.py, which has no
# stdlib file, so its two lines are below.  The data that
# find_frozen(..., withdata=True) answers is that source, not marshalled code,
# and get_frozen_object compiles it.
#
# The test family is there only while a test turns frozen modules on
# (test.support.import_helper.frozen_modules()), as in a CPython run from its
# build tree; the bootstrap names always are, as in CPython.  FrozenImporter is
# not on Grail's sys.meta_path, so none of this changes what an import
# statement finds: ``import __hello__'' reads the vendored file.

# name -> (source file under sys._stdlib_dir, or None; is a package;
#          origname; the frozen module the code is named for)
_FROZEN_BOOTSTRAP = {
    '_frozen_importlib': ('importlib/_bootstrap.py', False,
                          'importlib._bootstrap', 'importlib._bootstrap'),
    '_frozen_importlib_external': ('importlib/_bootstrap_external.py', False,
                                   'importlib._bootstrap_external',
                                   'importlib._bootstrap_external'),
    'zipimport': ('zipimport.py', False, 'zipimport', 'zipimport'),
}
_FROZEN_TEST = {
    '__hello__': ('__hello__.py', False, '__hello__', '__hello__'),
    '__hello_alias__': ('__hello__.py', False, '__hello__', '__hello__'),
    '__phello_alias__': ('__hello__.py', True, '__hello__', '__hello__'),
    '__phello_alias__.spam': ('__hello__.py', False, '__hello__', '__hello__'),
    '__phello__': ('__phello__/__init__.py', True, '__phello__', '__phello__'),
    '__phello__.__init__': ('__phello__/__init__.py', False, '<__phello__',
                            '__phello__'),
    '__phello__.ham': ('__phello__/ham/__init__.py', True, '__phello__.ham',
                       '__phello__.ham'),
    '__phello__.ham.__init__': ('__phello__/ham/__init__.py', False,
                                '<__phello__.ham', '__phello__.ham'),
    '__phello__.ham.eggs': ('__phello__/ham/eggs.py', False,
                            '__phello__.ham.eggs', '__phello__.ham.eggs'),
    '__phello__.spam': ('__phello__/spam.py', False, '__phello__.spam',
                        '__phello__.spam'),
    '__hello_only__': (None, False, None, 'frozen_only'),
}
# Tools/freeze/flag.py, which CPython freezes as __hello_only__.
_FROZEN_ONLY_SOURCE = 'initialized = True\nprint("Hello world!")\n'


def _use_frozen():
    # 1 is on and -1 off.  0, or no override at all, is the default, which is
    # off: a CPython run from its build tree, which is what the corpus's frozen
    # tests expect, and Grail loads nothing frozen.  Per session, in
    # SessionTemps: a module global would be committed with the module.
    return _state.get('frozen_override', 0) > 0


def _frozen_entry(name):
    entry = _FROZEN_BOOTSTRAP.get(name)
    if entry is None and _use_frozen():
        entry = _FROZEN_TEST.get(name)
    return entry


def _frozen_source(name, entry):
    relpath = entry[0]
    if relpath is None:
        return _FROZEN_ONLY_SOURCE
    stdlib = getattr(sys, '_stdlib_dir', None)
    if not stdlib:
        raise ImportError(f'cannot find the source of frozen object {name!r}',
                          name=name)
    with open(stdlib + '/' + relpath, encoding='utf-8') as f:
        return f.read()


def _frozen_module_names():
    """Returns the list of available frozen modules."""
    names = list(_FROZEN_BOOTSTRAP)
    if _use_frozen():
        names.extend(_FROZEN_TEST)
    return names


def _override_frozen_modules_for_tests(override, /):
    """(internal-only) Override PyConfig.use_frozen_modules.

    (-1: "off", 1: "on", 0: no override)
    See frozen_modules() in Lib/test/support/import_helper.py.
    """
    _state['frozen_override'] = override
    return None


def find_frozen(name, /, *, withdata=False):
    """Return info about the corresponding frozen module (if there is one) or None.

    The returned info (a 2-tuple):

     * data         the raw marshalled bytes
     * is_package   whether or not it is a package
     * origname     the originally frozen module's name, or None if not
                    a stdlib module (this will usually be the same as
                    the module's current name)
    """
    entry = _frozen_entry(name)
    if entry is None:
        return None
    data = None
    if withdata:
        # GRAIL: never empty.  CPython's data is the marshalled code, which an
        # empty module has too, and get_frozen_object reports empty data as
        # invalid; an empty source file (__phello__/ham/__init__.py) would be.
        source = _frozen_source(name, entry) or '\n'
        data = memoryview(source.encode('utf-8'))
    return (data, entry[1], entry[2])


def _no_frozen(name):
    return ImportError(f'No such frozen object named {name!r}', name=name)


def _invalid_frozen(name):
    return ImportError(f'Frozen object named {name!r} is invalid', name=name)


def get_frozen_object(name, data=None, /):
    """Create a code object for a frozen module."""
    if not isinstance(name, str):
        raise TypeError('get_frozen_object() argument 1 must be str, not '
                        f'{type(name).__name__}')
    entry = _frozen_entry(name)
    origin = name if entry is None else entry[3]
    if data is None:
        if entry is None:
            raise _no_frozen(name)
        return compile(_frozen_source(name, entry), f'<frozen {origin}>', 'exec')
    # GRAIL: what find_frozen(..., withdata=True) answered: source, not
    # marshal.  CPython takes any buffer, unmarshals it, and reports data that
    # is empty or no code as invalid; here, data that is not UTF-8 Python
    # source is.
    try:
        data = bytes(memoryview(data))
    except TypeError:
        raise TypeError('get_frozen_object() argument 2 must be bytes, not '
                        f'{type(data).__name__}') from None
    if not data:
        raise _invalid_frozen(name)
    try:
        return compile(data.decode('utf-8'), f'<frozen {origin}>', 'exec')
    except (UnicodeDecodeError, SyntaxError, ValueError):
        raise _invalid_frozen(name) from None


def init_frozen(name, /):
    """Initializes a frozen module."""
    return None


def is_frozen(name, /):
    """Returns True if the module name corresponds to a frozen module."""
    return _frozen_entry(name) is not None


def is_frozen_package(name, /):
    """Returns True if the module name is of a frozen package."""
    entry = _frozen_entry(name)
    if entry is None:
        raise _no_frozen(name)
    return entry[1]


# Extension modules ###########################################################

def create_dynamic(spec, file=None, /):
    """Create an extension module."""
    # CPython's checks, in its order, before it opens anything: the types
    # (_Py_ext_module_loader_info_init), then the extension cache's key, which
    # refuses a NUL in either.  A NUL used to reach dlopen, which stopped at it
    # and looked for whatever file name came before.
    name = spec.name
    origin = spec.origin
    if not isinstance(name, str):
        raise TypeError('module name must be a string')
    if not isinstance(origin, str):
        raise TypeError('module filename must be a string')
    if '\0' in origin or '\0' in name:
        raise ValueError('embedded null character')
    # GRAIL: the loader is the Smalltalk importlib class, which ``import
    # importlib`` does not reach (that is the Python package).  It loads the
    # file through the C shim and raises ImportError naming it if it cannot.
    import gemstone
    return gemstone['importlib'].___loadDynamic___(name, origin)


def exec_dynamic(mod, /):
    """Initialize an extension module."""
    return 0


def extension_suffixes():
    """Returns the list of file suffixes used to identify extension modules."""
    import importlib.machinery
    return list(importlib.machinery.EXTENSION_SUFFIXES)


def _override_multi_interp_extensions_check(override, /):
    """(internal-only) Override PyInterpreterConfig.check_multi_interp_extensions.

    (-1: "never", 1: "always", 0: no override)
    """
    # Grail has one interpreter, the main one.
    raise RuntimeError('_imp._override_multi_interp_extensions_check() '
                       'cannot be used in the main interpreter')


# The import lock #############################################################

# One per session, in SessionTemps: a lock held in a module global would be
# committed with the module, and two sessions taking it would conflict.
_state = _GrailSessionDict('_imp')


def _import_lock():
    lock = _state.get('lock')
    if lock is None:
        lock = _state['lock'] = _threading.RLock()
    return lock


def acquire_lock():
    """Acquires the interpreter's import lock for the current thread.

    This lock should be used by import hooks to ensure thread-safety when
    importing modules. On platforms without threads, this function does
    nothing.
    """
    _import_lock().acquire()


def release_lock():
    """Release the interpreter's import lock.

    On platforms without threads, this function does nothing.
    """
    try:
        _import_lock().release()
    except RuntimeError:
        raise RuntimeError('not holding the import lock') from None


def lock_held():
    """Return True if the import lock is currently held, else False.

    On platforms without threads, return False.
    """
    # By any thread, as CPython's answers.
    return _import_lock().locked()


# The rest ####################################################################

def source_hash(key, source):
    """The 8-byte hash of source, keyed with key, as a hash-based .pyc holds it."""
    from importlib.util import _siphash13
    return _siphash13(key, 0, memoryview(source).tobytes()).to_bytes(8, 'little')


def _fix_co_filename(code, path, /):
    """Changes code.co_filename to specify the passed-in file path.

      code
        Code object to change.
      path
        File path to use.
    """
    # Grail's code objects take their file from the module they compile.
    return None
