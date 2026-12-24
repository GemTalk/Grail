"""(Extremely) low-level import machinery bits as used by importlib."""

# GRAIL: CPython's _imp is a C module.  This is Grail's, in Python, answering
# from what Grail's import system knows.  importlib._bootstrap's BuiltinImporter
# and FrozenImporter are CPython's code over it.
#
#   * A built-in module is a name in sys.builtin_module_names: a module Grail
#     implements in Smalltalk and makes without a file.  create_builtin answers
#     the module itself, one object per session, as CPython's single-phase
#     built-ins are.
#   * Grail freezes nothing.  find_frozen answers None for every name, and a
#     request for a frozen module's code or package-ness raises CPython's
#     ImportError for a name that is not frozen.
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

def _frozen_module_names():
    """Returns the list of available frozen modules."""
    return ()


def _override_frozen_modules_for_tests(override, /):
    """(internal-only) Override PyConfig.use_frozen_modules.

    (-1: "off", 1: "on", 0: no override)
    See frozen_modules() in Lib/test/support/import_helper.py.
    """
    # Grail freezes nothing, so there is nothing for the override to switch.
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
    return None


def _no_frozen(name):
    return ImportError(f'No such frozen object named {name!r}', name=name)


def get_frozen_object(name, data=None, /):
    """Create a code object for a frozen module."""
    raise _no_frozen(name)


def init_frozen(name, /):
    """Initializes a frozen module."""
    return None


def is_frozen(name, /):
    """Returns True if the module name corresponds to a frozen module."""
    return False


def is_frozen_package(name, /):
    """Returns True if the module name is of a frozen package."""
    raise _no_frozen(name)


# Extension modules ###########################################################

def create_dynamic(spec, file=None, /):
    """Create an extension module."""
    # GRAIL: the loader is the Smalltalk importlib class, which ``import
    # importlib`` does not reach (that is the Python package).  It loads the
    # file through the C shim and raises ImportError naming it if it cannot.
    import gemstone
    return gemstone['importlib'].___loadDynamic___(spec.name, spec.origin)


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
    return _import_lock()._owner is not None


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
