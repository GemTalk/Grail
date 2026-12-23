"""A module or package whose name is not ASCII imports (#2784).

``import café`` raised ModuleNotFoundError while ``importlib.util.find_spec``
found ``café.py``, and a package ``pkgé`` imported as an empty namespace
package.  Grail checks that a module file's name matches the import in
case, by listing its directory, and the listing came back as raw UTF-8
bytes, which match no name that is not ASCII.

The case check itself still applies: ``Écu.py`` is not the module ``écu``.

Paths are shown relative to the directory the files were written to, as
ROOT.  Each case imports names of its own.  An exception is recorded as its
type and message.  Every expectation was measured against CPython 3.14 with
``--emit``, and is the same whether the file runs as ``__main__`` or is
imported.
"""

import importlib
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
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)
    return path


write('café.py', 'X = 1\n')
write('naé_from.py', 'X = 2\n')
write('naé_api.py', 'X = 3\n')
write('naé_dunder.py', 'X = 4\n')
write('pkgé/__init__.py', 'Y = 2\n')
write('pkgé/modü.py', 'Z = 3\n')
write('pkgë/__init__.py', 'from .modü import Z\nfrom . import modü\n')
write('pkgë/modü.py', 'Z = 4\n')
write('naé_defs.py', 'class Ça:\n    def mé(self):\n        return 5\n\ndef fé():\n    return 6\n')
write('Écu.py', 'X = 7\n')
write('naé_reload.py', 'X = 8\n')
sys.path.insert(0, ROOT)


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, str(e).replace(ROOT, 'ROOT'))


def shown(text):
    return text.replace(ROOT, 'ROOT')


def plain_import():
    import café
    return (café.X, café.__name__, shown(café.__file__), shown(repr(café)),
            'café' in sys.modules)


def from_import():
    from naé_from import X
    return X


def by_api():
    return (importlib.import_module('naé_api').X, __import__('naé_dunder').X)


def a_package_and_its_submodule():
    import pkgé.modü
    return (pkgé.Y, pkgé.modü.Z, pkgé.modü.__name__, pkgé.modü.__package__,
            [shown(p) for p in pkgé.__path__])


def relative_imports_inside():
    import pkgë
    return pkgë.Z, pkgë.modü.__name__


def what_it_defines():
    import naé_defs
    return (naé_defs.Ça.__module__, naé_defs.Ça.__qualname__, naé_defs.Ça().mé(),
            naé_defs.fé.__module__, naé_defs.fé())


def case_still_counts():
    try:
        import écu
        lower = 'imported'
    except ImportError as e:
        lower = '%s: %s' % (type(e).__name__, e)
    import Écu
    return lower, Écu.X


def reloaded():
    import naé_reload
    with open(place('naé_reload.py'), 'w', encoding='utf-8') as f:
        # Another length: CPython reuses its cached bytecode for a source of
        # the same size and modification second.
        f.write('X = 10\n')
    importlib.invalidate_caches()
    return importlib.reload(naé_reload) is naé_reload, naé_reload.X


ACTUAL = {
    'import café': outcome(plain_import),
    'from a non-ASCII module import a name': outcome(from_import),
    'import_module and __import__': outcome(by_api),
    'a non-ASCII package and submodule': outcome(a_package_and_its_submodule),
    'relative imports inside a non-ASCII package': outcome(relative_imports_inside),
    'a class and a function defined in one': outcome(what_it_defines),
    'Écu.py is not the module écu': outcome(case_still_counts),
    'reload': outcome(reloaded),
}

EXPECTED = {'import café': (1, 'café', 'ROOT/café.py', "<module 'café' from 'ROOT/café.py'>", True),
            'from a non-ASCII module import a name': 2,
            'import_module and __import__': (3, 4),
            'a non-ASCII package and submodule': (2, 3, 'pkgé.modü', 'pkgé', ['ROOT/pkgé']),
            'relative imports inside a non-ASCII package': (4, 'pkgë.modü'),
            'a class and a function defined in one': ('naé_defs', 'Ça', 5, 'naé_defs', 6),
            'Écu.py is not the module écu': ("ModuleNotFoundError: No module named 'écu'", 7),
            'reload': (True, 10)}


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
