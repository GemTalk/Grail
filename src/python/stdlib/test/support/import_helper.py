# GRAIL: trimmed test.support.import_helper.
#
# import_fresh_module builds a genuinely fresh module only where Grail can
# and the caller needs it (see its comments); otherwise it degrades to
# "import it normally and hand back the module object".  import_module maps
# a failed import to a clean SkipTest (CPython behavior) instead of an opaque
# error.

import importlib
# CPython's import_helper imports these two at its top, and test files lean on
# the side effect: ``import importlib'' alone does not bind the submodules, so
# test_warnings' test_issue31285 reads ``importlib.machinery'' having imported
# nothing but importlib and test.support.
import importlib.machinery
import importlib.util
import sys
import unittest

# CPython's import_helper imports unlink from os_helper at its top, and
# test_import reads it from here.
from .os_helper import unlink


def import_module(name, deprecated=False, *, required_on=()):
    try:
        __import__(name)
    except ImportError as exc:
        raise unittest.SkipTest("cannot import " + name + ": " + str(exc))
    return sys.modules[name]


def import_fresh_module(name, fresh=(), blocked=(), *, deprecated=False,
                        usefrozen=False):
    # Grail does NOT pop-and-reload an already-imported module (that trips the
    # loader's `sys.modules[name]` lookup mid-reload); it imports normally and
    # returns the existing module.  A module not yet imported is imported
    # genuinely fresh -- see below.
    #
    # `fresh=` IS honoured, though.  It names the modules the caller needs
    # actually present -- in practice the C accelerator, as in
    #   c_functools = import_fresh_module('functools', fresh=['_functools'])
    # CPython's helper yields None when one of those cannot be imported, and
    # test files are written against exactly that contract:
    #   @unittest.skipUnless(c_functools, 'requires the C _functools module')
    # Grail ships no C accelerators, so returning the pure-Python module for
    # the "C" variant made every such class run anyway -- and made
    # `self.module == c_functools` true for the PY variant too, so C-only
    # branches fired in both.  Answer None instead: the C-only classes skip,
    # and the py-variant comparisons come out False as they should.
    #
    # `blocked=` asks for the module WITHOUT its accelerator, which is what
    # Grail's pure-Python implementation usually already is -- bisect.py and
    # heapq.py deliberately leave their _bisect/_heapq shims unwired -- so it
    # is ignored unless blocking would change something (see
    # _import_without_accelerators below).
    for required in fresh:
        try:
            __import__(required)
        except ImportError:
            return None
    if blocked and not fresh:
        copy = _import_without_accelerators(name, blocked)
        if copy is not None:
            return copy
    # A module NOT yet imported CAN be imported fresh, and is: grail marks the
    # import session-local, so the module is built cold and recorded in no
    # canonical registry, and _end_fresh_import then drops it from sys.modules
    # again -- restoring sys.modules as CPython's helper does.  The caller then
    # holds the only reference, which is the property
    # test_struct's test__struct_reference_cycle_cleaned_up checks by watching
    # the module be collected.  An ALREADY-imported module keeps the old
    # behaviour above: its existing instance is returned.
    #
    # Only for a PLAIN fresh import -- no ``fresh=`` and no ``blocked=``.  Those
    # two ask for a module with or without its C accelerator, and the caller
    # then mixes the copy with the ordinary import's objects; a second,
    # session-local copy of a module such as xml.etree.ElementTree gave it
    # classes the rest of the package did not recognise ("expected an Element,
    # not Element") and cost test_xml_etree 140 tests.  Returning the ordinary
    # module, as before, is what those callers are built around here.
    if not fresh and not blocked and name not in sys.modules:
        import grail
        grail._begin_fresh_import(name)
        try:
            __import__(name)
            return sys.modules.get(name)
        finally:
            grail._end_fresh_import(name)
    # The NAMED module failing to import raises, as CPython's helper does
    # ("This function will raise ImportError if the named module cannot be
    # imported"); only a ``fresh=`` module failing answers None, above.
    __import__(name)
    # With ``fresh=``, CPython answers a NEW module object, and test_warnings
    # asserts it (``assertIsNot(original_warnings, c_warnings)``).  A native
    # module that can build an independent copy of itself does so here; for
    # every other module this answers None and the helper keeps answering the
    # module already imported.
    if fresh:
        import grail
        copy = grail._fresh_native_module(name)
        if copy is not None:
            return copy
    return sys.modules.get(name)


def _import_without_accelerators(name, blocked):
    """A session-local copy of ``name`` imported with every ``blocked`` module
    reading None in sys.modules, as CPython's helper builds it -- or None when
    the ordinary module holds nothing from a blocked module, so a copy would
    differ from it in nothing but identity.

    Grail does ship some accelerators: statistics.py ends ``from _statistics
    import _normal_dist_inv_cdf'', and the C shim answers.  Handing back the
    ordinary module for py_statistics then gave test_statistics a "pure
    Python" variant whose _normal_dist_inv_cdf was the C one.  Building the
    copy only when that is the case keeps every other caller -- the
    xml.etree.ElementTree one above most of all -- on the ordinary module.

    A name came from a blocked module when its value says so (``__module__``),
    or when it IS that module's public attribute of the same name: types.py
    begins ``from _types import *``, and those types' ``__module__`` is
    'builtins'.

    A package's submodules count, and are imported afresh with it, as
    CPython's helper removes them from sys.modules too: json's names from
    _json are in json.scanner, json.decoder and json.encoder, none in json."""
    try:
        __import__(name)
    except ImportError:
        return None
    missing = object()
    prefix = name + '.'
    family = [name] + [each for each in list(sys.modules)
                       if each.startswith(prefix)
                       and sys.modules[each] is not None]
    accelerators = [sys.modules[each] for each in blocked
                    if sys.modules.get(each) is not None]

    def from_blocked(module, key):
        value = getattr(module, key, None)
        if getattr(value, '__module__', None) in blocked:
            return True
        # Not a module both of them import, ``sys`` say.
        return (not key.startswith('_') and not isinstance(value, type(sys))
                and any(getattr(each, key, missing) is value
                        for each in accelerators))

    if not any(from_blocked(sys.modules[each], key)
               for each in family for key in dir(sys.modules[each])):
        return None
    import grail
    saved = {each: sys.modules.get(each, missing) for each in (*family, *blocked)}
    for each in family:
        del sys.modules[each]
    for each in blocked:
        sys.modules[each] = None
    for each in family:
        grail._begin_fresh_import(each)
    try:
        try:
            __import__(name)
        except ImportError:
            return None
        return sys.modules.get(name)
    finally:
        for each in family:
            grail._end_fresh_import_kept(each)
        # A submodule the fresh import added, and the original did not have,
        # goes too: CPython's helper removes the whole family again.
        for each in [each for each in list(sys.modules)
                     if each.startswith(prefix) and each not in saved]:
            del sys.modules[each]
        for each, value in saved.items():
            if value is missing:
                sys.modules.pop(each, None)
            else:
                sys.modules[each] = value


class frozen_modules:
    """Force frozen modules to be used (or not).

    This only applies to modules that haven't been imported yet.
    Also, some essential modules will always be imported frozen.

    CPython 3.14's ``@contextlib.contextmanager'', written as a class like the
    other helpers here.  Grail freezes nothing (see _imp), so the override it
    sets switches nothing.
    """

    def __init__(self, enabled=True):
        self._enabled = enabled

    def __enter__(self):
        import _imp
        _imp._override_frozen_modules_for_tests(1 if self._enabled else -1)
        return None

    def __exit__(self, *exc):
        import _imp
        _imp._override_frozen_modules_for_tests(0)
        return False


def ensure_lazy_imports(module, names):
    # No-op: Grail does not model lazy import machinery.
    return None


def unload(name):
    sys.modules.pop(name, None)


class ready_to_import:
    """Context manager putting a freshly written module on sys.path, yielding
    ``(name, path)`` -- CPython import_helper.ready_to_import, written as a
    plain class because Grail forbids @contextlib.contextmanager (the same
    reason os_helper's temp_dir and change_cwd are classes).

    This one really does need the filesystem, and Grail can do all of it:
    tempfile.mkdtemp, open(path, 'w'), and an import that honours sys.path.
    That last part is not obvious -- Grail searches its own bundled stdlib
    FIRST and sys.path LAST, deliberately, so a caller cannot shadow Grail's
    ``os'' -- but a name that Grail does not ship resolves out of sys.path
    exactly as CPython would (importlib >> ___moduleNameToPath___:).

    What a test gets from this is a module whose BODY it chose, which is the
    only way to observe module-scope behaviour that the test file's own module
    cannot have: test_super's test_shadowed_global needs a module that binds
    the name ``super''."""

    def __init__(self, name=None, source=""):
        self.name = name or "spam"
        self.source = source
        self._temp_dir = None
        self._tempdir_path = None
        self._old_module = None
        self._had_old_module = False

    def __enter__(self):
        from test.support import os_helper
        from test.support import script_helper
        self._temp_dir = os_helper.temp_dir()
        self._tempdir_path = self._temp_dir.__enter__()
        path = script_helper.make_script(self._tempdir_path, self.name,
                                         self.source)
        # Clear any already-imported module of this name, and remember whether
        # there WAS one -- restoring it is not the same as removing it.
        if self.name in sys.modules:
            self._old_module = sys.modules.pop(self.name)
            self._had_old_module = True
        sys.path.insert(0, self._tempdir_path)
        return self.name, path

    def __exit__(self, *exc):
        # Unwound in reverse, and every step guarded: an exception inside the
        # body must still leave sys.path and sys.modules as they were, or the
        # temporary directory stays on the search path for the rest of the run
        # and later imports of an unrelated name can find a stale file.
        try:
            sys.path.remove(self._tempdir_path)
        except ValueError:
            pass
        sys.modules.pop(self.name, None)
        if self._had_old_module:
            sys.modules[self.name] = self._old_module
        if self._temp_dir is not None:
            self._temp_dir.__exit__(*exc)
        return False


def _unload(name):
    """GRAIL: take ``name'' out of sys.modules the way the import machinery
    unloads a module, not the way a program deletes one.

    A program's ``del sys.modules[m]'' followed by ``import m'' asks for the
    module's body to run again, and for a module deployed in the repository
    Grail refuses that (docs/Persistent_Modules_and_Classes.md D6).  The
    helpers here delete modules only to put back what a test found, so they
    also forget that this session imported the module: its next import then
    binds the deployed module, as a fresh session's would.  Without that,
    test_importlib's metadata tests failed on every stone where email.parser
    or csv had been deployed, and on no other."""
    del sys.modules[name]
    import grail
    grail._forget_session_import(name)


class CleanImport:
    """Context manager to force import to return a new module reference.

    CPython 3.14's, less the frozen-importer override (``usefrozen'' is
    accepted and ignored: Grail imports nothing frozen).  The names leave
    sys.modules for the block and the original modules come back after it, so
    a test can assert that something does NOT import a module --
    test_dataclasses test_no_types_no_typing_import does, for typing.  This
    was a stub that removed nothing, and that assertion failed on its first
    line whenever typing was already imported.

    A module deployed in the repository is not rebuilt in the block: its
    import binds the deployed module, which is the one sys.modules held
    (see _unload).
    """

    def __init__(self, *module_names, usefrozen=False):
        self.original_modules = sys.modules.copy()
        for module_name in module_names:
            if module_name in sys.modules:
                module = sys.modules[module_name]
                # It is possible that module_name is just an alias for
                # another module (e.g. stub for modules renamed in 3.x).
                # In that case, we also need delete the real module to clear
                # the import cache.
                if module.__name__ != module_name:
                    _unload(module.__name__)
                _unload(module_name)

    def __enter__(self):
        return self

    def __exit__(self, *ignore_exc):
        sys.modules.update(self.original_modules)


def modules_setup():
    return sys.modules.copy(),


def modules_cleanup(oldmodules):
    """CPython 3.14's effect: every module imported since modules_setup()
    leaves sys.modules, but for ``encodings.*'' (the codec registry caches
    their functions), and the saved modules come back.  GRAIL: done by
    deleting the new names rather than by clearing sys.modules and refilling
    it, so the importer never sees an empty sys.modules, and through
    _unload, so a deployed module the block imported can be imported again."""
    for name in list(sys.modules):
        if name not in oldmodules and not name.startswith('encodings.'):
            _unload(name)
    sys.modules.update(oldmodules)


class isolated_modules:
    """Save modules on entry and cleanup on exit.

    CPython 3.14's ``@contextlib.contextmanager'' over modules_setup() and
    modules_cleanup(), written as a class like the other helpers here.
    test_httpservers' TestSSLDisabled sets ``sys.modules['ssl'] = None''
    inside it.
    """

    def __enter__(self):
        (self._saved,) = modules_setup()
        return None

    def __exit__(self, *exc):
        modules_cleanup(self._saved)
        return False


class DirsOnSysPath(object):
    """Context manager to temporarily add directories to sys.path.

    This makes a copy of sys.path, appends any directories given
    as positional arguments, then reverts sys.path to the copied
    settings when the context ends.

    Note that *all* sys.path modifications in the body of the
    context manager, including replacement of the object,
    will be reverted at the end of the block.

    Upstream's (3.14.8).  Grail's was a stub that added nothing, so a test that
    wrote a package to a temporary directory could not import it: 164 of
    test_importlib's errors were its resources tests' data01 and
    namespacedata01.
    """

    def __init__(self, *paths):
        self.original_value = sys.path[:]
        self.original_object = sys.path
        sys.path.extend(paths)

    def __enter__(self):
        return self

    def __exit__(self, *ignore_exc):
        sys.path = self.original_object
        sys.path[:] = self.original_value


def forget(modname):
    """Remove a module (and its dotted submodules) from sys.modules -- CPython
    import_helper.forget minus the .pyc cleanup Grail does not need."""
    unload(modname)
    import sys
    for name in list(sys.modules):
        if name.startswith(modname + '.'):
            del sys.modules[name]


def mock_register_at_fork(func):
    # bpo-30599: Mock os.register_at_fork() when importing the random module,
    # since this function doesn't allow to unregister callbacks and would leak
    # memory.
    from unittest import mock
    return mock.patch('os.register_at_fork', create=True)(func)


def make_legacy_pyc(source):
    """Move a PEP 3147/488 pyc file to its legacy pyc location.

    :param source: The file system path to the source file.  The source file
        does not need to exist, however the PEP 3147/488 pyc file must exist.
    :return: The file system path to the legacy pyc file.

    Upstream's (3.14.4), with shutil imported where it is used.  test_runpy
    imports it.  Grail writes no pyc files, so a caller gets the
    FileNotFoundError that a missing pyc gives upstream.
    """
    import shutil
    pyc_file = importlib.util.cache_from_source(source)
    assert source.endswith('.py')
    legacy_pyc = source + 'c'
    shutil.move(pyc_file, legacy_pyc)
    return legacy_pyc
