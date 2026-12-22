"""importlib.reload of a namespace package finds its portions again.

A namespace package (a directory with no ``__init__.py``) has no file to
re-read: its ``__file__`` is None.  CPython's reload finds the package's spec
again and resets ``__spec__`` and ``__path__`` from it, so a portion added to
sys.path since the import joins ``__path__``, and a package whose portions
are all gone raises ModuleNotFoundError.  Grail's reload opened ``__file__``
as a path, and None stopped the program with an error no ``except`` caught
(#2991).

Paths are shown relative to the directory the files were written to, as
ROOT.  Each case puts sys.path back as it was, in place, and imports names of
its own.  An exception is recorded as its type and message.  Every
expectation was measured against CPython 3.14 with ``--emit``, and is the
same whether the file runs as ``__main__`` or is imported.
"""

import importlib
import os
import sys
import tempfile
import zipfile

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


write('s/rnp_same/x.py')
write('s/rnp_kept/one.py', 'V = 1\n')
write('p1/rnp_grow/one.py', 'V = 2\n')
write('p2/rnp_grow/two.py', 'V = 3\n')
write('p1/rnp_other/one.py', 'V = 4\n')
write('p2/rnp_other/two.py', 'V = 5\n')
write('d/rnp_zipped/one.py', 'V = 6\n')
write('g/rnp_gone/one.py', 'V = 7\n')
write('t/rnp_spec/one.py', 'V = 8\n')
write('t2/rnp_spec/two.py', 'V = 9\n')
ZIP = place('rnp_archive.zip')
with zipfile.ZipFile(ZIP, 'w') as z:
    z.writestr('rnp_zipped/two.py', 'V = 10\n')


def outcome(fn):
    saved = sys.path[:]
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, str(e).replace(ROOT, 'ROOT'))
    finally:
        sys.path[:] = saved


def shown(path):
    if not isinstance(path, str):
        return path
    return path.replace(ROOT, 'ROOT')


def shown_all(paths):
    return [shown(p) for p in paths]


def same_module():
    sys.path.insert(0, place('s'))
    import rnp_same
    again = importlib.reload(rnp_same)
    return (again is rnp_same, rnp_same.__file__, shown_all(rnp_same.__path__))


def submodule_kept():
    sys.path.insert(0, place('s'))
    import rnp_kept.one
    rnp_kept = importlib.reload(sys.modules['rnp_kept'])
    return rnp_kept.one.V


def portion_added():
    sys.path.insert(0, place('p1'))
    import rnp_grow.one
    try:
        import rnp_grow.two
        before = 'imported'
    except ImportError as e:
        before = type(e).__name__
    sys.path.append(place('p2'))
    rnp_grow = importlib.reload(sys.modules['rnp_grow'])
    import rnp_grow.two
    return (before, rnp_grow.two.V, shown_all(rnp_grow.__path__))


def no_new_portion():
    sys.path.insert(0, place('p1'))
    import rnp_other
    importlib.reload(rnp_other)
    try:
        import rnp_other.two
        return 'imported'
    except ImportError as e:
        return '%s: %s' % (type(e).__name__, e)


def zip_portion():
    sys.path.insert(0, place('d'))
    sys.path.append(ZIP)
    import rnp_zipped
    importlib.reload(rnp_zipped)
    import rnp_zipped.two
    return (rnp_zipped.two.V, shown_all(rnp_zipped.__path__))


def portions_gone():
    sys.path.insert(0, place('g'))
    import rnp_gone
    sys.path.remove(place('g'))
    try:
        importlib.reload(rnp_gone)
        return 'reloaded'
    except ImportError as e:
        return (type(e).__name__, str(e), e.name)


def spec_renewed():
    sys.path.insert(0, place('t'))
    import rnp_spec
    sys.path.append(place('t2'))
    importlib.reload(rnp_spec)
    spec = rnp_spec.__spec__
    return (spec.name, spec.origin, shown_all(spec.submodule_search_locations),
            spec.parent)


ACTUAL = {
    'reloading a namespace package answers the same module': outcome(same_module),
    'a submodule bound on the package survives a reload': outcome(submodule_kept),
    'a portion added to sys.path joins __path__ on reload': outcome(portion_added),
    'a reload with no new portion still cannot import another': outcome(no_new_portion),
    'a reload keeps a portion in a zip on sys.path': outcome(zip_portion),
    'a reload with every portion gone raises ModuleNotFoundError': outcome(portions_gone),
    'a reload renews __spec__ from the portions found': outcome(spec_renewed),
}

EXPECTED = {'reloading a namespace package answers the same module': (True, None, ['ROOT/s/rnp_same']),
            'a submodule bound on the package survives a reload': 1,
            'a portion added to sys.path joins __path__ on reload': ('ModuleNotFoundError',
                                                                     3,
                                                                     ['ROOT/p1/rnp_grow',
                                                                      'ROOT/p2/rnp_grow']),
            'a reload with no new portion still cannot import another': 'ModuleNotFoundError: No '
                                                                        'module named '
                                                                        "'rnp_other.two'",
            'a reload keeps a portion in a zip on sys.path': (10,
                                                              ['ROOT/d/rnp_zipped',
                                                               'ROOT/rnp_archive.zip/rnp_zipped']),
            'a reload with every portion gone raises ModuleNotFoundError': ('ModuleNotFoundError',
                                                                            'spec not found for the '
                                                                            "module 'rnp_gone'",
                                                                            'rnp_gone'),
            'a reload renews __spec__ from the portions found': ('rnp_spec',
                                                                 None,
                                                                 ['ROOT/t/rnp_spec',
                                                                  'ROOT/t2/rnp_spec'],
                                                                 'rnp_spec')}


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
