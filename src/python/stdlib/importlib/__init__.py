# Minimal `importlib` Python facade for Grail.  Grail's Smalltalk-
# side `importlib` is the module loader; the Python-side stub here
# exposes the surface Jinja2 / Werkzeug / Flask reach for:
#
#   - ``import_module(name)``: returns the loaded module instance.
#   - ``importlib.util.find_spec(...)``: minimal namespace-package
#     detection.  Returns a ModuleSpec-like with ``loader`` and
#     ``submodule_search_locations`` so PackageLoader can inspect
#     them.  Filesystem-based discovery only — no zip support.
#
# The native Smalltalk loader is accessed by name shadowing: this
# Python module shadows the Smalltalk global, so user code that does
# ``import importlib`` lands here.  Internal Grail callers that need
# the real loader keep using the lower-case Smalltalk class symbol.

import os as _os

# ``importlib.__import__`` is CPython's own implementation of the built-in
# (Lib/importlib/_bootstrap.py).  Grail has one import system, the builtin's,
# so this is that function; test.test_importlib.util reads it as its "Source"
# importer.
from builtins import __import__


def _resolve_name(name, package, level):
    """CPython's ``importlib._bootstrap._resolve_name``: a relative name's
    absolute form, ``level`` dots up from ``package``."""
    bits = package.rsplit('.', level - 1)
    if len(bits) < level:
        raise ImportError('attempted relative import beyond top-level package')
    base = bits[0]
    return f'{base}.{name}' if name else base


def import_module(name, package=None):
    """Import a module by dotted name and return the module object.

    GRAIL: delegates back through Python's ``__import__`` builtin,
    which in turn routes through the Smalltalk loader, and answers the
    module sys.modules holds under the name, as CPython's ``_gcd_import``
    does.  It used to pass the leaf's name as ``fromlist``, which made the
    import read that name from the module it had just imported, and that
    read is what loads a module importlib.util.LazyLoader made lazy: the
    import loaded it.  A module the import left out of sys.modules is
    reached through its parents, as the old way reached it.

    A RELATIVE name is resolved against ``package`` exactly as CPython
    does.  It used to have its dots stripped and ``package`` ignored, so
    ``import_module('.warnings', package='pydantic')`` -- how pydantic's
    lazy ``__getattr__`` loads its own modules -- answered the STDLIB
    warnings module, and ``from pydantic import BaseModel`` failed."""
    if name.startswith('.'):
        if not package:
            raise TypeError("the 'package' argument is required to perform a "
                            f"relative import for {name!r}")
        level = 0
        for character in name:
            if character != '.':
                break
            level += 1
        name = _resolve_name(name[level:], package, level)
    # __import__ ignores the globals/locals args for an absolute import, and
    # Grail has no locals() builtin, so pass None rather than globals()/locals().
    mod = __import__(name, None, None, ())
    import sys as _sys
    try:
        return _sys.modules[name]
    except KeyError:
        for part in name.split('.')[1:]:
            mod = getattr(mod, part)
        return mod


def invalidate_caches():
    """``importlib.invalidate_caches()`` -- CPython's implementation verbatim:
    tell every meta-path finder that has the hook that a tree it indexed may
    have changed.

    Grail's own resolution caches nothing (every probe re-reads the
    filesystem), so the finders' hooks are all there is to call, but for one
    thing: CPython's PathFinder, a meta-path entry there and not in Grail,
    also has every namespace package's ``__path__`` find its portions again
    when next read.  ``_NamespacePath.___invalidate___()`` does that here.

    The Smalltalk ``importlib >> invalidate_caches'' does the same fan-out for
    callers on that side; this module shadows the Smalltalk global for Python
    code, so both surfaces need it.
    """
    import sys as _sys

    for finder in _sys.meta_path:
        try:
            hook = finder.invalidate_caches
        except AttributeError:
            continue
        hook()
    _NamespacePath.___invalidate___()


def reload(module):
    """``importlib.reload(module)`` — re-read the module's source and re-compile
    it in place, preserving the module object's identity (CPython semantics).

    GRAIL: delegates through the ``__reload__`` builtin, which routes to the
    Smalltalk loader's ``reload:`` (re-parse ``module.__file__`` + recompile the
    module's class + re-run its body on the same instance).  A module with no
    ``__file__`` (native/built-in) is returned unchanged.

    What CPython checks first is checked here, in its order
    (Lib/importlib/__init__.py, reload): the name is ``__spec__.name`` or else
    ``__name__``, and an object with neither is a TypeError; the module must be
    the one sys.modules holds under that name; and a module with no spec that
    no finder finds is a ModuleNotFoundError (bpo-29851).  ``__reload__`` took
    a str for a module and answered it unchanged, and answered a spec-less
    module unchanged too.  Grail's own modules, built in, have a spec
    (origin ``'built-in'``), so they are never searched for."""
    import sys
    try:
        name = module.__spec__.name
    except AttributeError:
        try:
            name = module.__name__
        except AttributeError:
            raise TypeError("reload() argument must be a module") from None
    if sys.modules.get(name) is not module:
        raise ImportError(f"module {name} not in sys.modules", name=name)
    if module.__spec__ is None and getattr(module, '__file__', None) is None:
        parent_name = name.rpartition('.')[0]
        if parent_name:
            try:
                parent = sys.modules[parent_name]
            except KeyError:
                raise ImportError(f"parent {parent_name!r} not in sys.modules",
                                  name=parent_name) from None
            pkgpath = parent.__path__
        else:
            pkgpath = None
        from importlib import _bootstrap
        if _bootstrap._find_spec(name, pkgpath, module) is None:
            raise ModuleNotFoundError(f"spec not found for the module {name!r}",
                                      name=name)
    return __reload__(module)


# importlib.util submodule attribute hook
class _UtilStub:
    """Lazily-populated stand-in for ``importlib.util``."""

    def find_spec(self, name, package=None, target=None):
        return find_spec(name, package, target)

    def spec_from_file_location(self, name, location=None, **kwargs):
        from .util import spec_from_file_location
        return spec_from_file_location(name, location, **kwargs)

    def spec_from_loader(self, name, loader, origin=None, is_package=None):
        return spec_from_loader(name, loader, origin=origin,
                                is_package=is_package)

    def module_from_spec(self, spec):
        from .util import module_from_spec
        return module_from_spec(spec)


util = _UtilStub()


class _Loader:
    """The loader find_spec and spec_from_file_location gave a source file
    before both gave importlib.machinery.SourceFileLoader, as CPython's do.
    Nothing builds one now; the class stays because a deployed module may
    have committed a spec that holds one, and a committed instance needs its
    class.

    It has the PEP 451 pair a caller runs it by: ``module_from_spec(spec)''
    asks ``create_module'', then ``spec.loader.exec_module(module)'' runs the
    file's source in the module.  sqlalchemy's test bootstrap loads its pytest
    plugin exactly that way."""

    def __init__(self, path):
        self.path = path

    def __eq__(self, other):
        """CPython's FileLoader.__eq__: a loader for the same file is equal,
        so two finds of one module answer equal specs."""
        return (self.__class__ == other.__class__ and
                self.__dict__ == other.__dict__)

    def __hash__(self):
        return hash(self.path)

    def create_module(self, spec):
        # None: the default module, as for CPython's SourceFileLoader.
        return None

    def exec_module(self, module):
        exec(self.get_code(module.__name__), module.__dict__)

    # The rest of SourceFileLoader's surface that runpy reads:
    # ``runpy.run_module(name)'' asks the spec's loader for get_code (and
    # is_package, to run a package's __main__), so every
    # ``runpy.run_module('docs_src.x', run_name='__main__')'' -- FastAPI's
    # python_types tutorials -- raised AttributeError.

    def get_filename(self, fullname=None):
        return self.path

    def get_source(self, fullname=None):
        with open(self.path, 'rb') as f:
            return f.read().decode('utf-8')

    def get_code(self, fullname=None):
        with open(self.path, 'rb') as f:
            source = f.read()
        return compile(source, self.path, 'exec', dont_inherit=True)

    def is_package(self, fullname=None):
        import os
        return os.path.basename(self.path) == '__init__.py'


# ``_ModuleSpec`` and ``ModuleSpec`` are NOT defined here.  They are the one
# Smalltalk ModuleSpec class (src/smalltalk/Python/ModuleSpec.gs), stamped into
# this module's namespace by importlib class >> registerModule:with: before this
# body runs.
#
# There used to be a four-slot Python class here.  Once the import machinery
# started building real specs of its own, defining a second class with the same
# name would have made ``isinstance(mod.__spec__, ModuleSpec)`` FALSE for every
# spec the machinery built -- two types, one name.  The machinery's class has to
# be the Smalltalk one, because it needs a spec for modules that load before any
# .py has run, so this side is the one that gives way.
#
# ``from importlib.machinery import ModuleSpec``, ``spec_from_file_location``
# and ``mod.__spec__`` therefore all answer the same type.


def spec_from_loader(name, loader, origin=None, is_package=None):
    """A ModuleSpec built from what the loader says, as CPython's.

    six installs a meta-path importer for its ``six.moves`` shims and asks for
    a spec this way; without this function ``import six`` failed at module
    scope, before any of the shims could be used.

    A loader that answers ``get_filename`` and was given no origin is a file
    loader: its spec is spec_from_file_location's, which has a location, a
    ``cached`` path and, for a package, the file's directory as its search
    location.  Any other spec has the origin it was given (or the loader's
    ``_ORIGIN``) and no location, and is a package when the loader's
    ``is_package`` says so, or ``is_package`` does.  Grail took the origin
    from the loader's ``path``, gave every spec a location, and gave a file
    loader's package no directory (test_importlib's FactoryTests).
    """
    if origin is None:
        origin = getattr(loader, '_ORIGIN', None)
    if not origin and hasattr(loader, 'get_filename'):
        from .util import spec_from_file_location
        if is_package is None:
            return spec_from_file_location(name, loader=loader)
        search = [] if is_package else None
        return spec_from_file_location(name, loader=loader,
                                       submodule_search_locations=search)
    if is_package is None:
        if hasattr(loader, 'is_package'):
            try:
                is_package = loader.is_package(name)
            except ImportError:
                is_package = None
        else:
            is_package = False
    return _ModuleSpec(name, loader, origin=origin, is_package=is_package)


def find_spec(name, package=None, target=None):
    """Locate the module-spec for ``name``.  Returns None if not found.

    CPython's order: a module already in sys.modules answers its own
    ``__spec__`` (ValueError if that is None), and anything else is searched
    for.  The search walks _search_roots(), which is Grail's own resolution
    order and is derived from THIS file's location.  It used to probe only
    under $GRAIL_DIR, which is unset in an ordinary session -- so find_spec
    answered None for every module, ``json'' and ``encodings'' included
    (test_codecs test_alias_modules_exist).

    A DOTTED name imports its parent and is looked for in the parent's
    ``__path__`` only, as in CPython: the roots joined with the whole name
    found ``pk.mod`` in another root's copy of ``pk`` (#1433), as the import
    system did.

    A RELATIVE name is resolved against ``package`` first, and is an
    ImportError with no package, as in CPython; ``package`` was ignored, so
    ``find_spec('.ham', 'spam')`` answered None.  The search is
    ``_bootstrap._find_spec``, which asks sys.meta_path in order, as
    CPython's does: a finder put there was never asked."""
    import sys as _sys
    fullname = name
    if name.startswith('.'):
        if not package:
            raise ImportError(f'no package specified for {name!r} '
                              '(required for relative module names)')
        level = len(name) - len(name.lstrip('.'))
        fullname = _resolve_name(name[level:], package, level)
    if fullname in _sys.modules:
        module = _sys.modules[fullname]
        if module is None:
            return None
        try:
            spec = module.__spec__
        except AttributeError:
            raise ValueError(f'{name}.__spec__ is not set') from None
        if spec is None:
            raise ValueError(f'{name}.__spec__ is None')
        return spec
    parent_name = fullname.rpartition('.')[0]
    parent_path = None
    if parent_name:
        parent = __import__(parent_name, fromlist=['__path__'])
        try:
            parent_path = parent.__path__
        except AttributeError as e:
            raise ModuleNotFoundError(
                f"__path__ attribute not found on {parent_name!r} "
                f"while trying to find {fullname!r}", name=fullname) from e
    from importlib import _bootstrap
    return _bootstrap._find_spec(fullname, parent_path)


def _find_spec_from_path(name, path=None):
    """CPython's ``importlib._bootstrap._find_spec_from_path``, which pyclbr
    reads a module by: a module already in sys.modules answers its own
    ``__spec__``, and anything else is searched for WITHOUT importing a
    parent.  ``path`` is the parent package's ``__path__``, in which the last
    component of ``name`` is looked for, as PathFinder does; None searches
    from the top, by the whole dotted name."""
    import sys as _sys
    if name in _sys.modules:
        module = _sys.modules[name]
        if module is None:
            return None
        try:
            spec = module.__spec__
        except AttributeError:
            raise ValueError(f'{name}.__spec__ is not set') from None
        if spec is None:
            raise ValueError(f'{name}.__spec__ is None')
        return spec
    if path is None:
        return find_spec(name)
    return _search(name, path)


def _search(name, path=None):
    """The import system's own search for ``name``, which it runs at the
    place of ``sys.meta_path``'s PathFinder entry (CPython's PathFinder role,
    #3091): ``path`` is the parent
    package's ``__path__``, in which the last component of ``name`` is looked
    for; None looks in Grail's roots (_search_roots()).  Nothing is imported
    and sys.modules is not consulted -- find_spec, _find_spec_from_path and
    _bootstrap._find_spec put those rules around it."""
    tail = name.rpartition('.')[2]
    if path is None:
        return _find_or_namespace(
            name, [_os.path.join(root, tail) for root in _search_roots()], None)
    entries = [_absolute_entry(str(entry)) for entry in path]
    return _find_or_namespace(
        name, [_os.path.join(entry, tail) for entry in entries if entry], path)


def _find_or_namespace(name, bases, path):
    """CPython's PathFinder order: a module or regular package at any of
    ``bases``, else one a ``sys.path_hooks`` finder answers for an entry that
    is not a directory (a zip archive), else -- only when nothing anywhere
    has the module -- a namespace package of the directories found on the
    way, as a spec with no loader and no origin."""
    portions = []
    spec = _spec_under(name, bases, portions)
    if spec is None:
        archived = {}
        spec = _path_hook_spec(name, path, archived)
        if spec is None and archived:
            portions = _in_path_order(name, path, portions, archived)
    if spec is None and portions:
        spec = _ModuleSpec(name, None, None, portions)
    return spec


def _in_path_order(name, path, directories, archived):
    """The portions of namespace package ``name`` in path order, as CPython's
    PathFinder collects them: each entry's directory, or the portions its
    archive's finder answered (``archived``, by entry).  A directory the
    entries do not name -- one of Grail's own roots -- keeps its place after
    them.  The import system orders them the same way (importlib class >>
    ___findViaPathHooks___:directoryPortions:)."""
    tail = name.rpartition('.')[2]
    ordered = []
    for entry in _path_entries(name, path) or ():
        if entry in archived:
            ordered.extend(p for p in archived[entry] if p not in ordered)
        else:
            candidate = _os.path.join(_absolute_entry(entry) or entry, tail)
            if candidate in directories and candidate not in ordered:
                ordered.append(candidate)
    ordered.extend(p for p in directories if p not in ordered)
    return ordered


def _file_spec(name, loader, origin, locations=None):
    """A spec for the source file ``origin``, located as the one CPython's
    FileFinder makes through spec_from_file_location: ``cached`` is its
    ``__pycache__`` path and ``has_location`` is true.  A spec built
    directly leaves ``_set_fileattr`` unset, so find_spec answered None for
    ``cached`` where spec_from_file_location answered the path for the same
    file -- and runpy takes its spec from the one while test_runpy builds
    the spec it expects with the other (#2955)."""
    spec = _ModuleSpec(name, loader, origin, locations)
    spec._set_fileattr = True
    return spec


def _spec_under(name, bases, portions=None):
    """The spec of module ``name`` at the first of ``bases`` that is one: a
    directory with an ``__init__.py`` or ``__init__.pyc`` (a package), else
    ``<base>.py`` or ``<base>.pyc``, in CPython's FileFinder order.  None when
    none is.  A directory with no ``__init__`` is a namespace portion,
    appended to ``portions`` when that is given: a module file beside it
    still wins, as in CPython's FileFinder.

    The loader is a SourceFileLoader or SourcelessFileLoader for the name and
    file, as FileFinder's is, and as spec_from_file_location gives a file:
    runpy takes its spec from here, and test_runpy builds the one it expects
    with spec_from_file_location, so the two have to agree."""
    from .machinery import SourceFileLoader, SourcelessFileLoader
    loaders = ((SourceFileLoader, '.py'), (SourcelessFileLoader, '.pyc'))
    for base in bases:
        namespace = False
        if _os.path.isdir(base):
            for loader, suffix in loaders:
                init = _os.path.join(base, '__init__' + suffix)
                if _os.path.isfile(init):
                    return _file_spec(name, loader(name, init), init, [base])
            namespace = True
        for loader, suffix in loaders:
            module = base + suffix
            if _os.path.isfile(module):
                return _file_spec(name, loader(name, module), module)
        if namespace and portions is not None:
            portions.append(base)
    return None


def _absolute_entry(entry):
    """The directory a path entry names, as CPython's FileFinder reads it: ''
    and '.' are the current directory, and any other relative entry is joined
    to it.  None for a relative entry when the current directory cannot be
    read.  The import system does the same (``importlib class >>
    ___absoluteEntry___:``)."""
    if entry.startswith('/'):
        return entry.rstrip('/') or '/'
    try:
        cwd = _os.getcwd()
    except OSError:
        return None
    rest = '' if entry == '.' else entry.removeprefix('./').rstrip('/')
    return cwd + '/' + rest if rest else cwd


def _path_entries(name, path=None):
    """The path entries ``name`` is looked for in: ``path``, else the loaded
    parent's ``__path__`` for a dotted name (None when it has none), else
    ``sys.path``."""
    import sys as _sys
    if path is None:
        parent = name.rpartition('.')[0]
        if parent:
            path = getattr(_sys.modules.get(parent), '__path__', None)
            if path is None:
                return None
        else:
            path = _sys.path
    return [entry for entry in list(path) if isinstance(entry, str)]


def _path_hook_spec(name, path=None, portions=None):
    """The spec for ``name`` that a finder from ``sys.path_hooks`` answers for
    a path entry that is not a directory -- a zip archive -- or None.  The
    entries are _path_entries'.  A directory was already searched, by
    _spec_under.  A spec with no loader is a namespace portion, recorded in
    ``portions``, by entry, when that is given.  It is the search the import
    system makes (importlib class >> ___findViaPathHooks___:), with CPython's
    ``sys.path_importer_cache``."""
    for entry in _path_entries(name, path) or ():
        if not entry or _os.path.isdir(entry):
            continue
        finder = _path_importer_cache(entry)
        find = getattr(finder, 'find_spec', None)
        if find is None:
            continue
        spec = find(name)
        if spec is None:
            continue
        if spec.loader is not None:
            return spec
        if portions is not None:
            portions[entry] = list(spec.submodule_search_locations or ())
    return None


def _path_importer_cache(entry):
    """CPython's PathFinder._path_importer_cache: the finder for a path entry,
    made by the first ``sys.path_hooks`` hook that does not raise ImportError
    and cached in ``sys.path_importer_cache``, None when none takes it."""
    import sys as _sys
    try:
        return _sys.path_importer_cache[entry]
    except KeyError:
        pass
    finder = None
    for hook in list(_sys.path_hooks):
        try:
            finder = hook(entry)
            break
        except ImportError:
            continue
    _sys.path_importer_cache[entry] = finder
    return finder


def _search_roots():
    """The directories Grail's module resolver searches, in ITS order.

    A Python-side mirror of the root list ``importlib >>
    ___moduleNameToPath___:`` builds: grailDir, grailDir/src/python/stdlib,
    then sys.path, then grailDir/src/python/bundled.  The order matters and is
    deliberate on the Smalltalk side -- Grail's ported stdlib has to win, so a
    directory a caller appends to sys.path cannot shadow Grail's own ``os`` or
    ``traceback``, while the third-party packages Grail bundles come LAST, so a
    user's own flask or jinja2 wins over them (#1713).  Anything that
    probes for a module's directory from Python has to honour the same rule or
    it will answer a different file than the one that got imported.

    ``importlib.resources`` uses this only for a module with no ``__file__``
    (a Smalltalk-native one); the ordinary path is to read the ``__path__`` /
    ``__file__`` the loader already recorded, which needs no re-derivation.
    Grail's ``extraSearchRoots`` is not reachable from Python and so is not
    represented here -- code that adds a root that way is Grail-specific and
    can ask the Smalltalk side directly.
    """
    import sys as _sys

    roots = []
    # Derived from THIS file rather than read from $GRAIL_DIR.  The env var is
    # what find_spec uses and it is normally right, but it is set by install.sh
    # and inherited -- an RPC gem takes the NetLDI's copy, which can name a
    # different checkout on a host that has more than one, and the Smalltalk
    # ___resolveGrailDir___ has a whole validation dance for exactly that.  This
    # module was LOADED from <grailDir>/src/python/stdlib/importlib/__init__.py,
    # so its own path names the checkout that is actually running, with nothing
    # to validate.  $GRAIL_DIR stays as the fallback for a session where
    # __file__ is somehow unavailable.
    stdlib = None
    here = globals().get('__file__')
    if here:
        stdlib = _os.path.dirname(_os.path.dirname(_os.path.abspath(str(here))))
        grail_dir = _os.path.dirname(_os.path.dirname(_os.path.dirname(stdlib)))
    else:
        grail_dir = _os.environ.get('GRAIL_DIR', '')
        if grail_dir:
            stdlib = _os.path.join(grail_dir, 'src', 'python', 'stdlib')
    if grail_dir:
        roots.append(grail_dir)
    if stdlib:
        roots.append(stdlib)
    for entry in getattr(_sys, 'path', []):
        entry = _absolute_entry(str(entry))
        if entry and entry not in roots:
            roots.append(entry)
    if stdlib:
        bundled = _os.path.join(_os.path.dirname(stdlib), 'bundled')
        if bundled not in roots:
            roots.append(bundled)
    return roots


def _grail_find_distributions(context=None):
    """``sys.meta_path[0].find_distributions(context)`` -- how
    importlib.metadata discovers installed distributions in Grail.

    CPython's ``Distribution.discover()`` asks every meta_path finder for
    ``find_distributions``, and its PathFinder answers by scanning
    ``context.path`` (sys.path by default) for ``*.dist-info``.  Grail's
    PathFinder entry has no ``find_distributions``, so GrailBuiltinImporter
    answers for both: the
    same scan, with a DEFAULT path of the roots Grail imports from -- its own
    tree, then sys.path, then its bundled packages (``_search_roots``).  The
    dist-info of the distributions Grail bundles (flask, werkzeug, ...) lives
    in that last root, so a user's own installed copy is found first, as the
    import finds its module first.  A context that names a path is searched as
    given.
    """
    from importlib.metadata import DistributionFinder, MetadataPathFinder

    if context is None:
        context = DistributionFinder.Context()
    if 'path' not in vars(context):
        context = DistributionFinder.Context(
            **dict(vars(context), path=_search_roots()))
    return MetadataPathFinder.find_distributions(context)


def __getattr__(name):
    """``importlib._bootstrap`` and ``importlib._bootstrap_external``, which
    CPython's importlib binds when it starts, because they are its import
    system.  Grail's import system is not them, so each loads when first
    asked for (test_importlib reads ``importlib._bootstrap._load``)."""
    if name in ('_bootstrap', '_bootstrap_external'):
        import sys as _sys
        __import__('importlib.' + name)
        return _sys.modules['importlib.' + name]
    raise AttributeError(f"module 'importlib' has no attribute {name!r}")
