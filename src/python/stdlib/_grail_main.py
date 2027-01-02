"""What ``python -m name`` runs, for importlib class >> runModule:.

find() is CPython's runpy._get_module_details with one difference: it does not
compile a module that is a source file, because Grail's loader does that when it
runs the file as ``__main__``.  A failure is answered as its message, which
CPython prints without a traceback.
"""

import sys


class _Error(Exception):
    pass


def _details(mod_name, roots):
    import importlib.machinery
    import importlib.util
    if mod_name.startswith("."):
        raise _Error("Relative module names not supported")
    pkg_name, _, _ = mod_name.rpartition(".")
    if pkg_name:
        # Try importing the parent to avoid catching initialization errors
        try:
            __import__(pkg_name)
        except ImportError as e:
            # If the parent or higher ancestor package is missing, find_spec()
            # below says so.  But do not allow other errors to be caught.
            if e.name is None or (e.name != pkg_name and
                    not pkg_name.startswith(e.name + ".")):
                raise
        # Warn if the module has already been imported under its normal name
        existing = sys.modules.get(mod_name)
        if existing is not None and not hasattr(existing, "__path__"):
            from warnings import warn_explicit
            warn_explicit("{0!r} found in sys.modules after import of "
                          "package {1!r}, but prior to execution of "
                          "{0!r}; this may result in unpredictable "
                          "behaviour".format(mod_name, pkg_name),
                          RuntimeWarning, "<frozen runpy>", 128)
    try:
        spec = importlib.util.find_spec(mod_name)
        if spec is None and roots and not pkg_name:
            spec = importlib.machinery.PathFinder.find_spec(mod_name, roots)
    except (ImportError, AttributeError, TypeError, ValueError) as ex:
        msg = "Error while finding module specification for {!r} ({}: {})"
        if mod_name.endswith(".py"):
            msg += (f". Try using '{mod_name[:-3]}' instead of "
                    f"'{mod_name}' as the module name.")
        raise _Error(msg.format(mod_name, type(ex).__name__, ex))
    if spec is None:
        raise _Error("No module named %s" % mod_name)
    if spec.submodule_search_locations is not None:
        if mod_name == "__main__" or mod_name.endswith(".__main__"):
            raise _Error("Cannot use package as __main__ module")
        try:
            return _details(mod_name + ".__main__", roots)
        except _Error as e:
            if mod_name not in sys.modules:
                raise  # No module loaded; being a package is irrelevant
            raise _Error("%s; %r is a package and cannot "
                         "be directly executed" % (e, mod_name))
    loader = spec.loader
    if loader is None:
        raise _Error("%r is a namespace package and cannot be executed"
                     % mod_name)
    if type(loader) is importlib.machinery.SourceFileLoader and spec.has_location:
        return mod_name, spec.origin
    try:
        code = loader.get_code(mod_name)
    except ImportError as e:
        raise _Error(format(e))
    if code is None:
        raise _Error("No code object available for %s" % mod_name)
    return mod_name, None


def find(mod_name, roots=()):
    """Answer [name, path, None] or [None, None, why there is nothing to run].

    roots are the directories Smalltalk code added to the search (importlib
    class >> addSearchRoot:), which find_spec() does not know.
    path is None for a module that is not a source file on disk (one in a zip
    archive, say), which runpy runs.
    """
    try:
        name, path = _details(mod_name, list(roots))
    except _Error as e:
        return [None, None, str(e)]
    return [name, path, None]


def run(mod_name):
    """Run a module that is not a source file on disk as ``__main__``."""
    import runpy
    runpy._run_module_as_main(mod_name)
    return sys.modules["__main__"]
