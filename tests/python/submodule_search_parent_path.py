"""A submodule is looked for in its parent package's ``__path__`` only (#1433).

CPython finds ``pk.mod`` by asking each entry of ``pk.__path__``.  Grail
also joined the dotted name onto every directory on its search path, so with
two directories on ``sys.path`` that each hold a ``pk``, the first one's
``pk`` was imported and a ``pk/mod.py`` that only the second one holds was
imported as its submodule.  A regular package beside namespace portions of
the same name (test_namespace_pkgs' LegacySupport) took a submodule from a
portion the same way, and ``importlib.util.find_spec`` answered a spec for
it.

The other direction has to keep working: a ``__path__`` that a package
extends or replaces is where its submodules are found.

``importlib.reload`` of a module whose file has gone finds it again, as
CPython's does.  Grail read the old file, and the Smalltalk error that
raised escaped every Python handler: test_api's
test_reload_location_changed never ran its exits, and the sys.path entry it
left made a later test import a stale package.

Paths are shown relative to the directory the files were written to, as
ROOT.  Each case puts sys.path back as it was and imports names of its own.
An exception is recorded as its type and message.  Every expectation was
measured against CPython 3.14 with ``--emit``, and is the same whether the
file runs as ``__main__`` or is imported.
"""

import importlib
import importlib.util
import os
import sys
import tempfile

RESULTS = {}

ROOT = os.path.realpath(tempfile.mkdtemp())


def place(rel):
    return os.path.join(ROOT, *rel.split('/'))


def write(rel, text=''):
    path = place(rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write(text)
    return path


# Everything is written before the first import, so no finder has listed a
# directory that later changes.
write('a1/ssp_a/__init__.py')
write('a1/ssp_a/one.py', 'V = 1\n')
write('a2/ssp_a/__init__.py')
write('a2/ssp_a/two.py', 'V = 2\n')
write('b1/ssp_b/__init__.py')
write('b1/ssp_b/one.py', 'V = 1\n')
write('b2/ssp_b/one.py', 'V = "portion"\n')
write('b2/ssp_b/two.py', 'V = 2\n')
write('c1/ssp_c/__init__.py')
write('c2/ssp_c/sub/x.py', 'V = 2\n')
write('d1/ssp_d/__init__.py')
write('d2/ssp_d/two.py', 'V = 2\n')
write('e1/ssp_e/__init__.py')
write('e2/elsewhere/core.py', 'V = "elsewhere"\n')
write('f1/ssp_f/__init__.py')
write('f2/ssp_f/two.py', 'V = 2\n')
write('g1/ssp_g.py', 'V = 1\n')
write('g2/ssp_g/x.py', 'V = 2\n')
write('h1/ssp_h.py', 'V = 1\n')
write('i1/ssp_i.py', 'V = 1\n')


def outcome(fn):
    saved = sys.path
    contents = saved[:]
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, str(e).replace(ROOT, 'ROOT'))
    finally:
        sys.path = saved
        sys.path[:] = contents


def shown(path):
    if not isinstance(path, str):
        return path
    return path.replace(ROOT, 'ROOT')


def shown_all(paths):
    return [shown(p) for p in paths]


def missing(name):
    try:
        importlib.import_module(name)
        return 'imported'
    except ImportError as e:
        return '%s: %s' % (type(e).__name__, e)


def another_roots_copy():
    sys.path[:0] = [place('a1'), place('a2')]
    import ssp_a.one
    return (shown_all(ssp_a.__path__), ssp_a.one.V, missing('ssp_a.two'),
            'ssp_a.two' in sys.modules)


def find_spec_of_another_roots_copy():
    sys.path[:0] = [place('a1'), place('a2')]
    import ssp_a
    return importlib.util.find_spec('ssp_a.two')


def beside_namespace_portions():
    sys.path[:0] = [place('b1'), place('b2')]
    import ssp_b.one
    return (ssp_b.one.V, missing('ssp_b.two'),
            os.path.basename(ssp_b.__file__),
            'namespace' in str(ssp_b.__loader__).lower())


def namespace_subpackage_elsewhere():
    sys.path[:0] = [place('c1'), place('c2')]
    import ssp_c
    return missing('ssp_c.sub'), importlib.util.find_spec('ssp_c.sub')


def appended_path():
    sys.path[:0] = [place('d1'), place('d2')]
    import ssp_d
    before = missing('ssp_d.two')
    ssp_d.__path__.append(place('d2/ssp_d'))
    import ssp_d.two
    return before, ssp_d.two.V, shown(ssp_d.two.__file__)


def replaced_path():
    sys.path[:0] = [place('e1')]
    import ssp_e
    ssp_e.__path__ = [place('e2/elsewhere')]
    import ssp_e.core
    return ssp_e.core.V, shown(ssp_e.core.__file__)


def find_spec_imports_the_parent():
    sys.path[:0] = [place('f1'), place('f2')]
    before = 'ssp_f' in sys.modules
    spec = importlib.util.find_spec('ssp_f.two')
    return before, 'ssp_f' in sys.modules, spec


def a_module_is_no_package():
    sys.path[:0] = [place('g1'), place('g2')]
    import ssp_g
    try:
        spec = importlib.util.find_spec('ssp_g.x')
    except ModuleNotFoundError as e:
        spec = '%s: %s (name=%r)' % (type(e).__name__, e, e.name)
    return ssp_g.V, missing('ssp_g.x'), spec


def reload_into_a_package():
    sys.path[:0] = [place('h1')]
    import ssp_h
    os.mkdir(place('h1/ssp_h'))
    os.rename(place('h1/ssp_h.py'), place('h1/ssp_h/__init__.py'))
    importlib.invalidate_caches()
    reloaded = importlib.reload(ssp_h)
    return (reloaded is ssp_h, shown(ssp_h.__file__), shown_all(ssp_h.__path__),
            shown(ssp_h.__spec__.origin), shown(ssp_h.__loader__.path))


def reload_with_the_file_gone():
    sys.path[:0] = [place('i1')]
    import ssp_i
    os.remove(place('i1/ssp_i.py'))
    importlib.invalidate_caches()
    try:
        importlib.reload(ssp_i)
        return 'reloaded'
    except ModuleNotFoundError as e:
        return '%s: %s (name=%r)' % (type(e).__name__, e, e.name)


ACTUAL = {
    "a submodule only in another root's copy of the package is not found":
        outcome(another_roots_copy),
    "find_spec answers None for it": outcome(find_spec_of_another_roots_copy),
    'a regular package takes no submodule from a namespace portion beside it':
        outcome(beside_namespace_portions),
    "a namespace subpackage only in another root's copy is not found":
        outcome(namespace_subpackage_elsewhere),
    'a directory appended to __path__ is searched': outcome(appended_path),
    'a replaced __path__ is searched': outcome(replaced_path),
    'find_spec of a submodule imports its parent': outcome(find_spec_imports_the_parent),
    'a module of the same name is no package': outcome(a_module_is_no_package),
    'reload finds a module that became a package': outcome(reload_into_a_package),
    'reload of a module whose file is gone raises': outcome(reload_with_the_file_gone),
}

EXPECTED = {"a submodule only in another root's copy of the package is not found": (['ROOT/a1/ssp_a'],
                                                                                    1,
                                                                                    'ModuleNotFoundError: No '
                                                                                    "module named 'ssp_a.two'",
                                                                                    False),
            'find_spec answers None for it': None,
            'a regular package takes no submodule from a namespace portion beside it': (1,
                                                                                        'ModuleNotFoundError: '
                                                                                        'No module named '
                                                                                        "'ssp_b.two'",
                                                                                        '__init__.py',
                                                                                        False),
            "a namespace subpackage only in another root's copy is not found": ('ModuleNotFoundError: No '
                                                                                "module named 'ssp_c.sub'",
                                                                                None),
            'a directory appended to __path__ is searched': ('ModuleNotFoundError: No module named '
                                                             "'ssp_d.two'",
                                                             2,
                                                             'ROOT/d2/ssp_d/two.py'),
            'a replaced __path__ is searched': ('elsewhere', 'ROOT/e2/elsewhere/core.py'),
            'find_spec of a submodule imports its parent': (False, True, None),
            'a module of the same name is no package': (1,
                                                        "ModuleNotFoundError: No module named 'ssp_g.x'; "
                                                        "'ssp_g' is not a package",
                                                        'ModuleNotFoundError: __path__ attribute not found on '
                                                        "'ssp_g' while trying to find 'ssp_g.x' "
                                                        "(name='ssp_g.x')"),
            'reload finds a module that became a package': (True,
                                                            'ROOT/h1/ssp_h/__init__.py',
                                                            ['ROOT/h1/ssp_h'],
                                                            'ROOT/h1/ssp_h/__init__.py',
                                                            'ROOT/h1/ssp_h/__init__.py'),
            'reload of a module whose file is gone raises': 'ModuleNotFoundError: spec not found for the '
                                                            "module 'ssp_i' (name='ssp_i')"}


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


for _name, _got in ACTUAL.items():
    _want = EXPECTED.get(_name, '<no expectation>')
    RESULTS[_name] = (_got == _want) or ('got: ' + repr(_got)[:200] + ' want: ' + repr(_want)[:200])


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        pprint.pprint(ACTUAL, width=100, sort_dicts=False)
    else:
        for name, got in RESULTS.items():
            if got is True:
                print('OK', name)
            else:
                print('FAIL', name, got)
