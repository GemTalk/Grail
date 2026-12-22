"""An import searches the sys.path a program rebound, not the one it replaced.

``sys.path = [...]`` (and the same for ``sys.meta_path`` and
``sys.path_importer_cache``) is an ordinary attribute assignment, and every
import after it searches the new list: importlib.test.util.import_state,
which test_importlib's namespace-package tests run under, rebinds all four
exactly so.  Grail's native search read the list sys started with, so a
directory put on a rebound sys.path was never searched, one taken off it
still was, and a rebound sys.path_importer_cache was never filled.

Paths are shown relative to the directory the files were written to, as
ROOT.  Each case runs in its own function, and puts sys.path,
sys.meta_path and sys.path_importer_cache back as they were.  An exception
is recorded as its type and message.  Every expectation was measured against
CPython 3.14 with ``--emit``, and is the same whether the file runs as
``__main__`` or is imported.
"""

import importlib
import importlib.util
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


write('a/spr_a.py', 'X = 1\n')
write('old/spr_old.py', 'X = 2\n')
write('c/spr_c.py', 'X = 3\n')
write('p/spr_pkg/__init__.py')
write('p/spr_pkg/sub.py', 'Y = 4\n')
write('n1/spr_ns/one.py', 'V = 5\n')
write('n2/spr_ns/two.py', 'V = 6\n')
write('gone/spr_gone.py', 'X = 7\n')
write('f/spr_f.py', 'X = 8\n')
ZIP = place('spr_archive.zip')
with zipfile.ZipFile(ZIP, 'w') as z:
    z.writestr('spr_zipped.py', 'Z = 9\n')


def outcome(fn):
    saved = (sys.path, sys.meta_path, sys.path_importer_cache)
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, str(e).replace(ROOT, 'ROOT'))
    finally:
        sys.path, sys.meta_path, sys.path_importer_cache = saved


def shown(path):
    if not isinstance(path, str):
        return path
    return path.replace(ROOT, 'ROOT')


def put_on():
    sys.path = [place('a')] + sys.path
    import spr_a
    return spr_a.X


def taken_off():
    # Put a directory on the list sys has, then rebind sys.path to a copy
    # without it: the directory must no longer be searched.  The original
    # list is the one outcome puts back, so the directory comes off it after.
    original = sys.path
    original.insert(0, place('old'))
    try:
        sys.path = [p for p in original if p != place('old')]
        import spr_old
        return spr_old.X
    finally:
        original.remove(place('old'))


def appended():
    sys.path = list(sys.path)
    sys.path.append(place('c'))
    import spr_c
    return spr_c.X


def a_package():
    sys.path = [place('p')] + sys.path
    import spr_pkg.sub
    return (spr_pkg.sub.Y, shown(spr_pkg.__file__))


def a_namespace_package():
    sys.path = [place('n1'), place('n2')] + sys.path
    import spr_ns.one
    import spr_ns.two
    return (spr_ns.one.V, spr_ns.two.V, sorted(shown(p) for p in spr_ns.__path__))


def a_zip():
    old_cache = sys.path_importer_cache
    sys.path = [ZIP] + sys.path
    sys.path_importer_cache = {}
    import spr_zipped
    return (spr_zipped.Z,
            type(sys.path_importer_cache.get(ZIP)).__name__,
            ZIP in old_cache)


class Recorder:
    def __init__(self):
        self.asked = []

    def find_spec(self, name, path=None, target=None):
        self.asked.append(name)
        return None


def a_meta_path_finder():
    recorder = Recorder()
    sys.meta_path = [recorder] + sys.meta_path
    try:
        import spr_virtual
    except ImportError as e:
        return (recorder.asked, type(e).__name__, str(e))
    return (recorder.asked, 'imported')


def restored():
    saved = sys.path
    sys.path = [place('gone')] + saved
    sys.path = saved
    import spr_gone
    return spr_gone.X


def find_spec_sees_it():
    sys.path = [place('f')] + sys.path
    return shown(importlib.util.find_spec('spr_f').origin)


def read_back():
    # The rebound list is the one Python reads back.
    new = [place('f')] + sys.path
    sys.path = new
    return (sys.path is new, sys.modules['sys'].path is new)


ACTUAL = {
    'a directory put on a rebound sys.path is searched': outcome(put_on),
    'a directory taken off by a rebind is not searched': outcome(taken_off),
    'appending to a rebound sys.path': outcome(appended),
    'a package on a rebound sys.path': outcome(a_package),
    'a namespace package on a rebound sys.path': outcome(a_namespace_package),
    'a zip on a rebound sys.path fills a rebound sys.path_importer_cache': outcome(a_zip),
    'a finder on a rebound sys.meta_path is asked': outcome(a_meta_path_finder),
    'a directory on a sys.path put back is not searched': outcome(restored),
    'importlib.util.find_spec searches a rebound sys.path': outcome(find_spec_sees_it),
    'Python reads the rebound list back': outcome(read_back),
}

EXPECTED = {'a directory put on a rebound sys.path is searched': 1,
            'a directory taken off by a rebind is not searched': 'ModuleNotFoundError: No module named '
                                                                 "'spr_old'",
            'appending to a rebound sys.path': 3,
            'a package on a rebound sys.path': (4, 'ROOT/p/spr_pkg/__init__.py'),
            'a namespace package on a rebound sys.path': (5, 6, ['ROOT/n1/spr_ns', 'ROOT/n2/spr_ns']),
            'a zip on a rebound sys.path fills a rebound sys.path_importer_cache': (9, 'zipimporter', False),
            'a finder on a rebound sys.meta_path is asked': (['spr_virtual'],
                                                             'ModuleNotFoundError',
                                                             "No module named 'spr_virtual'"),
            'a directory on a sys.path put back is not searched': 'ModuleNotFoundError: No module named '
                                                                  "'spr_gone'",
            'importlib.util.find_spec searches a rebound sys.path': 'ROOT/f/spr_f.py',
            'Python reads the rebound list back': (True, True)}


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
