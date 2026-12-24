"""The part of CPython's ``importlib._bootstrap`` that callers reach for by name.

CPython's module IS its import system.  Grail's import system is Smalltalk
(``importlib >> ___moduleNameToPath___:`` and the methods around it), so this
module is not how Grail imports anything.  What it carries are the functions
tests and tools call directly:

    _load(spec), _load_unlocked(spec)   load the module a spec names
    _exec(spec, module)                 run a spec's module again in an
                                        existing module (reload)
    _find_spec(name, path, target)      ask sys.meta_path for a spec
    _load_module_shim(self, fullname)   the deprecated load_module(), for a
                                        loader that has exec_module

They are CPython 3.14.8's code, over Grail's ``module_from_spec`` and
``_init_module_attrs`` (importlib.util), which the import system's own
Python-visible paths already use.

``_find_spec`` walks ``sys.meta_path`` as CPython's does.  CPython's last
finder there is PathFinder, and Grail's list holds ``importlib.machinery``'s
PathFinder in that place from its first read, as the place Grail's import
system runs its path search (#3091).  So this asks that search
(``importlib._search``) where it meets the entry, and so answers what an
import would find.  A list without the entry has the search asked after
every finder, as the import does.  A GrailBuiltinImporter is asked before
any of them, wherever it sits, as the import asks it.  ``importlib.util.find_spec``
searches through ``_find_spec``, as CPython's does.

CPython's per-module import locks (``_ModuleLock``, ``_blocking_on``) are not
here: they keep tables in module globals, and a deployed Grail module commits
its globals to the database.  ``_ModuleLockManager`` and
``_ImportLockContext`` take no lock.
"""

import sys
import warnings as _warnings

from importlib import ModuleSpec, spec_from_loader, _resolve_name, _search
from importlib.util import module_from_spec, _init_module_attrs


def _object_name(obj):
    try:
        return obj.__qualname__
    except AttributeError:
        return type(obj).__qualname__


def _verbose_message(message, *args, verbosity=1):
    """Print the message to stderr if -v/PYTHONVERBOSE is turned on."""
    if sys.flags.verbose >= verbosity:
        if not message.startswith(('#', 'import ')):
            message = '# ' + message
        print(message.format(*args), file=sys.stderr)


class _ModuleLockManager:
    """CPython's context manager for a module's import lock.  Grail keeps no
    per-module lock table (see the module docstring), so this takes none."""

    def __init__(self, name):
        self._name = name

    def __enter__(self):
        return None

    def __exit__(self, *args, **kwargs):
        return None


class _ImportLockContext:
    """CPython's context manager for the global import lock; takes none."""

    def __enter__(self):
        return None

    def __exit__(self, exc_type, exc_value, exc_traceback):
        return None


def _exec(spec, module):
    """Execute the spec's specified module in an existing module's namespace."""
    name = spec.name
    with _ModuleLockManager(name):
        if sys.modules.get(name) is not module:
            msg = f'module {name!r} not in sys.modules'
            raise ImportError(msg, name=name)
        try:
            if spec.loader is None:
                if spec.submodule_search_locations is None:
                    raise ImportError('missing loader', name=spec.name)
                # Namespace package.
                _init_module_attrs(spec, module, override=True)
            else:
                _init_module_attrs(spec, module, override=True)
                if not hasattr(spec.loader, 'exec_module'):
                    msg = (f"{_object_name(spec.loader)}.exec_module() not found; "
                           "falling back to load_module()")
                    _warnings.warn(msg, ImportWarning)
                    spec.loader.load_module(name)
                else:
                    spec.loader.exec_module(module)
        finally:
            # Update the order of insertion into sys.modules for module
            # clean-up at shutdown.
            module = sys.modules.pop(spec.name)
            sys.modules[spec.name] = module
    return module


def _load_backward_compatible(spec):
    # It is assumed that all callers have been warned about using load_module()
    # appropriately before calling this function.
    try:
        spec.loader.load_module(spec.name)
    except:
        if spec.name in sys.modules:
            module = sys.modules.pop(spec.name)
            sys.modules[spec.name] = module
        raise
    # The module must be in sys.modules at this point!
    # Move it to the end of sys.modules.
    module = sys.modules.pop(spec.name)
    sys.modules[spec.name] = module
    if getattr(module, '__loader__', None) is None:
        try:
            module.__loader__ = spec.loader
        except AttributeError:
            pass
    if getattr(module, '__package__', None) is None:
        try:
            # Since module.__path__ may not line up with
            # spec.submodule_search_paths, we can't necessarily rely
            # on spec.parent here.
            module.__package__ = module.__name__
            if not hasattr(module, '__path__'):
                module.__package__ = spec.name.rpartition('.')[0]
        except AttributeError:
            pass
    if getattr(module, '__spec__', None) is None:
        try:
            module.__spec__ = spec
        except AttributeError:
            pass
    return module


def _load_unlocked(spec):
    # A helper for direct use by the import system.
    if spec.loader is not None:
        # Not a namespace package.
        if not hasattr(spec.loader, 'exec_module'):
            msg = (f"{_object_name(spec.loader)}.exec_module() not found; "
                    "falling back to load_module()")
            _warnings.warn(msg, ImportWarning)
            return _load_backward_compatible(spec)

    module = module_from_spec(spec)

    # This must be done before putting the module in sys.modules
    # (otherwise an optimization shortcut in import.c becomes
    # wrong).
    spec._initializing = True
    try:
        sys.modules[spec.name] = module
        try:
            if spec.loader is None:
                if spec.submodule_search_locations is None:
                    raise ImportError('missing loader', name=spec.name)
                # A namespace package so do nothing.
            else:
                spec.loader.exec_module(module)
        except:
            try:
                del sys.modules[spec.name]
            except KeyError:
                pass
            raise
        # Move the module to the end of sys.modules.
        # We don't ensure that the import-related module attributes get
        # set in the sys.modules replacement case.  Such modules are on
        # their own.
        module = sys.modules.pop(spec.name)
        sys.modules[spec.name] = module
        _verbose_message('import {!r} # {!r}', spec.name, spec.loader)
    finally:
        spec._initializing = False

    return module


def _load(spec):
    """Return a new module object, loaded by the spec's loader.

    The module is not added to its parent.

    If a module is already in sys.modules, that existing module gets
    clobbered.

    """
    with _ModuleLockManager(spec.name):
        return _load_unlocked(spec)


def _load_module_shim(self, fullname):
    """Load the specified module into sys.modules and return it.

    This method is deprecated.  Use loader.exec_module() instead.

    """
    msg = ("the load_module() method is deprecated and slated for removal in "
           "Python 3.15; use exec_module() instead")
    _warnings.warn(msg, DeprecationWarning)
    spec = spec_from_loader(fullname, self)
    if fullname in sys.modules:
        module = sys.modules[fullname]
        _exec(spec, module)
        return sys.modules[fullname]
    else:
        return _load(spec)


def _found(name, spec, is_reload):
    # The parent import may have already imported this module.
    if not is_reload and name in sys.modules:
        module = sys.modules[name]
        try:
            __spec__ = module.__spec__
        except AttributeError:
            # We use the found spec since that is the one that
            # we would have used if the parent module hadn't
            # beaten us to the punch.
            return spec
        else:
            if __spec__ is None:
                return spec
            else:
                return __spec__
    return spec


def _is_grail_importer(finder):
    """True for the GrailBuiltinImporter Grail pins on sys.meta_path."""
    return type(finder).__name__ == 'GrailBuiltinImporter'


def _find_spec(name, path, target=None):
    """Find a module's spec."""
    meta_path = sys.meta_path
    if meta_path is None:
        raise ImportError("sys.meta_path is None, Python is likely "
                          "shutting down")

    # gh-130094: Copy sys.meta_path so that we have a consistent view of the
    # list while iterating over it.
    meta_path = list(meta_path)
    if not meta_path:
        _warnings.warn('sys.meta_path is empty', ImportWarning)

    # We check sys.modules here for the reload case.  While a passed-in
    # target will usually indicate a reload there is no guarantee, whereas
    # sys.modules provides one.
    is_reload = name in sys.modules
    # GRAIL: a GrailBuiltinImporter is asked first wherever it sits, as the
    # import system asks it, so a finder cannot take a module Grail ships
    # (tests/python/meta_path_finders.py).  What it ships is the file the path
    # search finds first, and the search's spec is the one answered: its
    # loader compiles the source, where the importer's own spec names the
    # importer, whose get_code is None, and runpy runs a module by get_code.
    for finder in meta_path:
        if _is_grail_importer(finder):
            spec = finder.find_spec(name, path)
            if spec is not None:
                return _found(name, _search(name, path) or spec, is_reload)
    # GRAIL: the import system's path search plays CPython's PathFinder, at
    # PathFinder's place in the list (#3091), or after every finder when the
    # list has no PathFinder.
    from importlib.machinery import PathFinder
    searched = False
    for finder in meta_path:
        if finder is PathFinder:
            searched = True
            spec = _search(name, path)
            if spec is not None:
                return _found(name, spec, is_reload)
            continue
        if _is_grail_importer(finder):
            continue
        with _ImportLockContext():
            try:
                find_spec = finder.find_spec
            except AttributeError:
                continue
            else:
                spec = find_spec(name, path, target)
        if spec is not None:
            return _found(name, spec, is_reload)
    if not searched:
        spec = _search(name, path)
        if spec is not None:
            return _found(name, spec, is_reload)
    return None
