"""A traceback finds a frame's source through its module's loader.

CPython's traceback hands each frame's globals to linecache.lazycache()
before it reads any line, so a module whose source only its loader can give
-- one imported from a zip archive, or built by a loader with get_source()
-- still shows its lines.  Grail's traceback never did:

* extract_stack() and StackSummary.extract() answered no line for such a
  frame (test_zipimport testTraceback);
* extract_tb() showed one only because it falls back to the text Grail
  embeds in each frame.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib
import importlib.abc
import importlib.machinery
import io
import linecache
import os
import shutil
import sys
import tempfile
import traceback
import zipfile

EXPECTED = {
    'a frame from a zip archive': ['def do_raise(): raise TypeError', 'def do_raise(): raise TypeError', True, True],
    'a frame from a loader with get_source': ['raise KeyError(x)', 'raise KeyError(x)', 'raise KeyError(x)', 'x = 1'],
    'a file on disk still reads from disk': ['raise ValueError', 'raise ValueError'],
}

_ZIP_SRC = 'def do_raise(): raise TypeError\n'
_LOADER_SRC = 'x = 1\ndef boom():\n    raise KeyError(x)\n'


def _caught(func):
    try:
        func()
    except Exception as e:
        return e.__traceback__.tb_next
    raise AssertionError('no exception')


def check_a_frame_from_a_zip_archive():
    root = tempfile.mkdtemp()
    path = os.path.join(root, 'junk.zip')
    with zipfile.ZipFile(path, 'w') as z:
        z.writestr('pre/fix/tb_zip_mod.py', _ZIP_SRC)
    sys.path.insert(0, os.path.join(path, 'pre', 'fix'))
    try:
        linecache.clearcache()
        mod = importlib.import_module('tb_zip_mod')
        tb = _caught(mod.do_raise)
        out = [traceback.extract_tb(tb, 1)[0].line,
               traceback.extract_stack(tb.tb_frame, 1)[0].line]
        s = io.StringIO()
        traceback.print_tb(tb, 1, s)
        out.append('    def do_raise(): raise TypeError\n' in s.getvalue())
        out.append(mod.__file__ in linecache.cache)
        return out
    finally:
        sys.path.remove(os.path.join(path, 'pre', 'fix'))
        sys.modules.pop('tb_zip_mod', None)
        shutil.rmtree(root)


class _SourceLoader(importlib.abc.Loader):
    def create_module(self, spec):
        return None

    def exec_module(self, module):
        exec(compile(_LOADER_SRC, module.__file__, 'exec'), module.__dict__)

    def get_source(self, name):
        return _LOADER_SRC


class _SourceFinder(importlib.abc.MetaPathFinder):
    def __init__(self, filename):
        self.filename = filename

    def find_spec(self, name, path=None, target=None):
        if name != 'tb_loader_mod':
            return None
        spec = importlib.machinery.ModuleSpec(name, _SourceLoader(),
                                              origin=self.filename)
        spec.has_location = True
        return spec


def check_a_frame_from_a_loader_with_get_source():
    # A module only its loader has the source of: there is no file at
    # filename.  The import system puts it in sys.modules, as it does any
    # module a finder finds.
    linecache.clearcache()
    filename = os.path.join(tempfile.gettempdir(), 'no-such-dir', 'tb_loader_mod.py')
    finder = _SourceFinder(filename)
    sys.meta_path.insert(0, finder)
    try:
        mod = importlib.import_module('tb_loader_mod')
        tb = _caught(mod.boom)
        summary = traceback.StackSummary.extract(traceback.walk_tb(tb))
        return [traceback.extract_tb(tb, 1)[0].line,
                traceback.extract_stack(tb.tb_frame, 1)[0].line,
                summary[0].line,
                linecache.getline(filename, 1).strip()]
    finally:
        sys.meta_path.remove(finder)
        sys.modules.pop('tb_loader_mod', None)


def _disk_raise():
    raise ValueError


def check_a_file_on_disk_still_reads_from_disk():
    linecache.clearcache()
    tb = _caught(_disk_raise)
    return [traceback.extract_tb(tb, 1)[0].line,
            traceback.extract_stack(tb.tb_frame, 1)[0].line]


def _results():
    checks = {
        'a frame from a zip archive': check_a_frame_from_a_zip_archive,
        'a frame from a loader with get_source': check_a_frame_from_a_loader_with_get_source,
        'a file on disk still reads from disk': check_a_file_on_disk_still_reads_from_disk,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in sorted(_results().items()):
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
