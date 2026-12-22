"""A namespace package's loader is importlib.machinery.NamespaceLoader.

CPython's finder answers a namespace package's spec with no loader, and
``_init_module_attrs`` then gives it one: a ``NamespaceLoader`` whose
``_path`` is the spec's ``submodule_search_locations``, stored as both
``__spec__.loader`` and ``__loader__``.  The module's repr is built from that
loader, so it reads ``<module 'name' (namespace) from [...]>``, and
importlib.abc registers the class as an InspectLoader.  Grail left both None,
so the repr was a bare ``<module 'name'>`` and an ``isinstance`` test for the
loader answered False (#2990).

Paths are shown relative to the directory the files were written to, as
ROOT.  Each case puts sys.path back as it was, in place, and imports names of
its own.  An exception is recorded as its type and message.  Every
expectation was measured against CPython 3.14 with ``--emit``, and is the
same whether the file runs as ``__main__`` or is imported.
"""

import importlib
import importlib.abc
import importlib.machinery
import importlib.util
import os
import sys
import tempfile

RESULTS = {}

ROOT = os.path.realpath(tempfile.mkdtemp())


def write(rel, text=''):
    path = os.path.join(ROOT, *rel.split('/'))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write(text)
    return path


def place(rel):
    return os.path.join(ROOT, *rel.split('/'))


write('a/nsl_kind/x.py')
write('a/nsl_abc/x.py')
write('a/nsl_repr/x.py')
write('a/nsl_two/one.py')
write('b/nsl_two/two.py')
write('a/nsl_calls/x.py')
write('a/nsl_path/x.py')
write('a/nsl_code/x.py')
write('a/nsl_outer/nsl_inner/x.py')
write('a/nsl_regular/__init__.py')
write('a/nsl_found/x.py')


def outcome(fn):
    saved = sys.path[:]
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, str(e).replace(ROOT, 'ROOT'))
    finally:
        sys.path[:] = saved


def shown(text):
    return text.replace(ROOT, 'ROOT')


def loader_kind():
    sys.path.insert(0, place('a'))
    import nsl_kind
    loader = nsl_kind.__loader__
    return (type(loader).__name__, loader is nsl_kind.__spec__.loader,
            isinstance(loader, importlib.machinery.NamespaceLoader))


def loader_abc():
    sys.path.insert(0, place('a'))
    import nsl_abc
    loader = nsl_abc.__loader__
    return (isinstance(loader, importlib.abc.Loader),
            isinstance(loader, importlib.abc.InspectLoader),
            issubclass(importlib.machinery.NamespaceLoader,
                       importlib.abc.InspectLoader))


def module_repr():
    sys.path.insert(0, place('a'))
    import nsl_repr
    return shown(repr(nsl_repr))


def two_portions_repr():
    sys.path.insert(0, place('a'))
    sys.path.append(place('b'))
    import nsl_two
    return shown(repr(nsl_two))


def loader_calls():
    sys.path.insert(0, place('a'))
    import nsl_calls
    loader = nsl_calls.__loader__
    return (loader.is_package('nsl_calls'), loader.get_source('nsl_calls'),
            loader.create_module(nsl_calls.__spec__),
            loader.exec_module(nsl_calls))


def loader_path():
    sys.path.insert(0, place('a'))
    import nsl_path
    loader = nsl_path.__loader__
    return ([shown(p) for p in loader._path], loader._path is nsl_path.__path__)


def loader_code():
    sys.path.insert(0, place('a'))
    import nsl_code
    code = nsl_code.__loader__.get_code('nsl_code')
    space = {}
    exec(code, space)
    return (type(code).__name__, sorted(k for k in space if k != '__builtins__'))


def nested():
    sys.path.insert(0, place('a'))
    import nsl_outer.nsl_inner
    inner = nsl_outer.nsl_inner
    return (type(inner.__loader__).__name__, shown(repr(inner)))


def regular_package():
    sys.path.insert(0, place('a'))
    import nsl_regular
    return isinstance(nsl_regular.__loader__, importlib.machinery.NamespaceLoader)


def from_spec():
    sys.path.insert(0, place('a'))
    spec = importlib.util.find_spec('nsl_found')
    module = importlib.util.module_from_spec(spec)
    return (type(module.__loader__).__name__, module.__loader__ is spec.loader,
            module.__file__, shown(repr(module)))


ACTUAL = {
    "a namespace package's loader is a NamespaceLoader, on the module and the spec": outcome(loader_kind),
    'NamespaceLoader is registered as an importlib.abc.InspectLoader': outcome(loader_abc),
    "a namespace package's repr names its portion": outcome(module_repr),
    "a namespace package's repr names every portion": outcome(two_portions_repr),
    "the loader's methods answer as CPython's do": outcome(loader_calls),
    "the loader's _path is the package's __path__": outcome(loader_path),
    "the loader's code is empty": outcome(loader_code),
    'a namespace package inside one has a NamespaceLoader too': outcome(nested),
    'a regular package has no NamespaceLoader': outcome(regular_package),
    'module_from_spec gives a namespace spec a NamespaceLoader': outcome(from_spec),
}

EXPECTED = {"a namespace package's loader is a NamespaceLoader, on the module and the spec": ('NamespaceLoader',
                                                                                               True,
                                                                                               True),
             'NamespaceLoader is registered as an importlib.abc.InspectLoader': (True, True, True),
             "a namespace package's repr names its portion": "<module 'nsl_repr' (namespace) from "
                                                             "['ROOT/a/nsl_repr']>",
             "a namespace package's repr names every portion": "<module 'nsl_two' (namespace) from "
                                                               "['ROOT/a/nsl_two', 'ROOT/b/nsl_two']>",
             "the loader's methods answer as CPython's do": (True, '', None, None),
             "the loader's _path is the package's __path__": (['ROOT/a/nsl_path'], True),
             "the loader's code is empty": ('code', []),
             'a namespace package inside one has a NamespaceLoader too': ('NamespaceLoader',
                                                                          "<module 'nsl_outer.nsl_inner' "
                                                                          '(namespace) from '
                                                                          "['ROOT/a/nsl_outer/nsl_inner']>"),
             'a regular package has no NamespaceLoader': False,
             'module_from_spec gives a namespace spec a NamespaceLoader': ('NamespaceLoader',
                                                                           True,
                                                                           None,
                                                                           "<module 'nsl_found' (namespace) "
                                                                           "from ['ROOT/a/nsl_found']>")}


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
