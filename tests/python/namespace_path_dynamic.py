"""A namespace package's ``__path__`` follows the path it was found on (#2992).

A namespace package (a directory with no ``__init__.py``) is made of every
directory of its name on its parent path: ``sys.path`` for a top-level
package, the parent package's ``__path__`` for a nested one.  CPython's
``__path__`` is a ``_NamespacePath`` that finds its portions again whenever
it is read and that parent path has changed, or ``importlib.invalidate_caches()``
has run since.  So a directory appended to ``sys.path`` that holds a portion
joins ``__path__``, and anything that walks ``__path__`` sees it.  Grail's
``__path__`` was a list fixed at the first import.

Paths are shown relative to the directory the files were written to, as
ROOT.  Each case puts sys.path back as it was and imports names of its own.
An exception is recorded as its type and message.  Every expectation was
measured against CPython 3.14 with ``--emit``, and is the same whether the
file runs as ``__main__`` or is imported.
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
    with open(path, 'w') as f:
        f.write(text)
    return path


# Everything is written before the first import, so no finder has listed a
# directory that later changes -- except in invalidated(), which is the point.
write('a1/npd_a/one.py', 'V = 1\n')
write('a2/npd_a/two.py', 'V = 2\n')
write('b1/npd_b/one.py')
write('b2/npd_b/two.py')
write('c1/npd_c/child/one.py', 'V = 1\n')
write('c2/npd_c/child/two.py', 'V = 2\n')
write('c3/npd_c/child/three.py', 'V = 3\n')
write('d1/npd_d/one.py')
write('d2/npd_d/two.py')
write('e1/npd_e/one.py')
write('f1/npd_f/one.py')
os.makedirs(place('f2'))
write('g1/npd_g/one.py')
write('h1/npd_h/one.py')
write('k1/npd_k/one.py')
write('k2/npd_k/two.py')
write('l1/npd_l/one.py')
write('l2/npd_l/two.py')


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
        return type(e).__name__


def grows_on_import():
    sys.path.insert(0, place('a1'))
    import npd_a
    before = shown_all(npd_a.__path__)
    sys.path.append(place('a2'))
    import npd_a.two
    return before, shown_all(npd_a.__path__), npd_a.two.V


def grows_when_read():
    sys.path.insert(0, place('b1'))
    import npd_b
    sys.path.append(place('b2'))
    path = npd_b.__path__
    return (len(path), place('b2/npd_b') in path, shown(path[1]),
            [shown(p) for p in path])


def nested_grows():
    sys.path[0:0] = [place('c1'), place('c2')]
    import npd_c.child.one
    import npd_c.child.two
    before = (len(npd_c.__path__), len(npd_c.child.__path__))
    absent = missing('npd_c.child.three')
    sys.path.append(place('c3'))
    import npd_c.child.three
    return (before, absent, len(npd_c.__path__), len(npd_c.child.__path__),
            npd_c.child.three.V, shown_all(npd_c.child.__path__))


def shrinks():
    sys.path[0:0] = [place('d1'), place('d2')]
    import npd_d
    before = shown_all(npd_d.__path__)
    sys.path.remove(place('d1'))
    return before, shown_all(npd_d.__path__), missing('npd_d.one')


def every_portion_gone():
    sys.path.insert(0, place('e1'))
    import npd_e
    sys.path.remove(place('e1'))
    return shown_all(npd_e.__path__)


def invalidated():
    sys.path.insert(0, place('f1'))
    sys.path.append(place('f2'))
    import npd_f
    write('f2/npd_f/two.py', 'V = 6\n')
    before = len(npd_f.__path__)
    importlib.invalidate_caches()
    return before, shown_all(npd_f.__path__)


def surface():
    sys.path.insert(0, place('g1'))
    import npd_g
    path = npd_g.__path__
    return (type(path).__name__, isinstance(path, list), shown(repr(path)),
            npd_g.__spec__.submodule_search_locations is path)


def append_and_set():
    sys.path.insert(0, place('h1'))
    import npd_h
    path = npd_h.__path__
    path.append(place('h_extra'))
    appended = shown_all(path)
    path[0] = place('h_first')
    return appended, shown_all(path), shown(repr(path))


def after_reload():
    sys.path.insert(0, place('k1'))
    import npd_k
    importlib.reload(npd_k)
    sys.path.append(place('k2'))
    return type(npd_k.__path__).__name__, shown_all(npd_k.__path__)


def rebound_sys_path():
    sys.path = [place('l1')] + sys.path
    import npd_l
    sys.path.append(place('l2'))
    return shown_all(npd_l.__path__)


ACTUAL = {
    'a portion appended to sys.path joins __path__ on the next import':
        outcome(grows_on_import),
    'reading __path__ finds a portion appended to sys.path': outcome(grows_when_read),
    'a nested package follows its parent __path__ as it grows': outcome(nested_grows),
    'a portion taken off sys.path leaves __path__': outcome(shrinks),
    'with every portion gone __path__ keeps its last portions': outcome(every_portion_gone),
    'invalidate_caches finds a portion made since in a sys.path directory':
        outcome(invalidated),
    'it is a _NamespacePath, not a list, and the spec holds the same one': outcome(surface),
    'append and item assignment change the stored list': outcome(append_and_set),
    'a reloaded namespace package still follows sys.path': outcome(after_reload),
    'a rebound sys.path is the one followed': outcome(rebound_sys_path),
}

EXPECTED = {'a portion appended to sys.path joins __path__ on the next import': (['ROOT/a1/npd_a'],
                                                                                 ['ROOT/a1/npd_a',
                                                                                  'ROOT/a2/npd_a'],
                                                                                 2),
            'reading __path__ finds a portion appended to sys.path': (2,
                                                                      True,
                                                                      'ROOT/b2/npd_b',
                                                                      ['ROOT/b1/npd_b', 'ROOT/b2/npd_b']),
            'a nested package follows its parent __path__ as it grows': ((2, 2),
                                                                         'ModuleNotFoundError',
                                                                         3,
                                                                         3,
                                                                         3,
                                                                         ['ROOT/c1/npd_c/child',
                                                                          'ROOT/c2/npd_c/child',
                                                                          'ROOT/c3/npd_c/child']),
            'a portion taken off sys.path leaves __path__': (['ROOT/d1/npd_d', 'ROOT/d2/npd_d'],
                                                             ['ROOT/d2/npd_d'],
                                                             'ModuleNotFoundError'),
            'with every portion gone __path__ keeps its last portions': ['ROOT/e1/npd_e'],
            'invalidate_caches finds a portion made since in a sys.path directory': (1,
                                                                                     ['ROOT/f1/npd_f',
                                                                                      'ROOT/f2/npd_f']),
            'it is a _NamespacePath, not a list, and the spec holds the same one': ('_NamespacePath',
                                                                                    False,
                                                                                    "_NamespacePath(['ROOT/g1/npd_g'])",
                                                                                    True),
            'append and item assignment change the stored list': (['ROOT/h1/npd_h', 'ROOT/h_extra'],
                                                                  ['ROOT/h_first', 'ROOT/h_extra'],
                                                                  "_NamespacePath(['ROOT/h_first', "
                                                                  "'ROOT/h_extra'])"),
            'a reloaded namespace package still follows sys.path': ('_NamespacePath',
                                                                    ['ROOT/k1/npd_k', 'ROOT/k2/npd_k']),
            'a rebound sys.path is the one followed': ['ROOT/l1/npd_l', 'ROOT/l2/npd_l']}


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
