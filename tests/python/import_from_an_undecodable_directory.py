"""Importing from a directory whose name is not valid UTF-8 (#3314).

A POSIX directory name is bytes.  os.fsdecode spells each byte that is not
UTF-8 as a surrogate escape (PEP 383), so such a directory goes on sys.path
as a str holding one, and CPython searches it like any other: a module found
there has that str in its __file__, __spec__.origin, __cached__ and a
package's __path__.  CPython's test_pydoc imports from one
(test_html_doc_undecodable_path).

Grail's import system dropped the entry: it kept only the sys.path entries
that were Smalltalk strings, and a str holding a surrogate is not one.  When
the entry was kept, the GsFile primitives were handed the WTF-8 of the
escapes instead of the bytes they came from, and so looked for a different
directory.  Now the importer carries the str and converts it only where a
file is touched.

A method's source cannot hold a surrogate, so the module's code carries its
file as CPython's stderr writes it, '\\udcff' spelled out.  Python code never
sees that spelling: co_filename, and so a frame's, a traceback's and a
warning's filename, is the module's __file__ (#3553).

macOS refuses to create such a name (EILSEQ).  There every row answers
'not run', on CPython and on Grail alike, so the rows read the same on both
platforms and are exercised on Linux, where CI runs.  An HFS+ disk
image takes one, so mkdtemp(dir=<a mounted image>) runs them on a Mac.

EXPECTED is CPython 3.14's output, printed by running this file with
--emit; mismatches() is what the Smalltalk test case asserts is empty.
"""

import errno
import importlib
import importlib.util
import inspect
import os
import shutil
import sys
import tempfile
import traceback
import warnings

RESULTS = {}
ACTUAL = {}

ROOT = os.path.realpath(tempfile.mkdtemp())
DIR = os.path.join(os.fsencode(ROOT), b'undec\xff')
NOT_RUN = 'not run: the filesystem refuses a name that is not UTF-8'


def shown(value):
    """value with ROOT spelled ROOT and the cache tag TAG, so the rows read
    the same wherever the directory is made and whichever implementation
    answers."""
    if isinstance(value, str):
        tag = sys.implementation.cache_tag
        return ascii(value.replace(ROOT, 'ROOT').replace(tag, 'TAG'))
    if isinstance(value, (list, tuple)):
        return type(value)(shown(v) for v in value)
    return value


def write(relative, text):
    path = os.path.join(DIR, os.fsencode(relative))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write(text)
    return path


MODULE = 'X = 42\n'
PACKAGE = 'A = 1\n'
SUBMODULE = '''B = 2

def boom():
    raise ValueError("boom")
'''
NAMESPACE_PART = 'C = 3\n'
FRAMES = '''import logging, os, sys, warnings

T = type('T', (), {})

def frame_globals():
    return sys._getframe().f_globals is globals()

def warn():
    with warnings.catch_warnings(record=True) as caught:
        warnings.simplefilter('always')
        warnings.warn('careful', UserWarning)
    return caught

def warn_skipping():
    with warnings.catch_warnings(record=True) as caught:
        warnings.simplefilter('always')
        warnings.warn('careful', UserWarning,
                      skip_file_prefixes=(os.path.dirname(__file__),))
    return caught

def a_frame():
    return sys._getframe()

def a_log_record():
    records = []
    class Keep(logging.Handler):
        def emit(self, record):
            records.append(record)
    logger = logging.Logger('udimp')
    logger.addHandler(Keep())
    logger.warning('careful')
    return records[0]

class C:
    def m(self):
        pass

L = lambda: None
'''


def a_module():
    import udimp_mod
    return (udimp_mod.X, shown(udimp_mod.__file__),
            shown(udimp_mod.__spec__.origin),
            type(udimp_mod.__loader__).__name__)


def a_package():
    import udimp_pkg
    return (udimp_pkg.A, shown(udimp_pkg.__file__),
            shown(list(udimp_pkg.__path__)))


def a_submodule():
    import udimp_pkg.sub
    return (udimp_pkg.sub.B, shown(udimp_pkg.sub.__file__),
            shown(udimp_pkg.sub.__cached__))


def a_namespace_package():
    import udimp_ns.part
    return (udimp_ns.part.C, udimp_ns.__file__, shown(list(udimp_ns.__path__)))


def find_spec():
    spec = importlib.util.find_spec('udimp_spec')
    return (shown(spec.origin), spec.loader is not None)


def a_traceback():
    import udimp_pkg.sub
    try:
        udimp_pkg.sub.boom()
    except ValueError as exc:
        last = traceback.extract_tb(exc.__traceback__)[-1]
        return (last.name, last.lineno, last.line)


def the_source():
    import udimp_frames
    return inspect.getsource(udimp_frames.frame_globals).splitlines()[0]


def frame_globals():
    import udimp_frames
    return udimp_frames.frame_globals()


def a_warning():
    import udimp_frames
    caught = udimp_frames.warn()
    return [(w.category.__name__, str(w.message), w.lineno) for w in caught]


def filenames_are_the_file():
    # Everywhere Python reads the file a function came from.
    import udimp_frames
    import udimp_pkg.sub
    file = udimp_frames.__file__
    frame = udimp_frames.a_frame()
    try:
        udimp_pkg.sub.boom()
    except ValueError as exc:
        tb = exc.__traceback__
        while tb.tb_next is not None:
            tb = tb.tb_next
        summary = traceback.extract_tb(exc.__traceback__)[-1]
    sub = udimp_pkg.sub.__file__
    return {'co_filename': udimp_frames.warn.__code__.co_filename == file,
            'a method': udimp_frames.C.m.__code__.co_filename == file,
            'a lambda': udimp_frames.L.__code__.co_filename == file,
            'getattr': getattr(frame.f_code, 'co_filename') == file,
            'a frame': frame.f_code.co_filename == file,
            'a traceback': tb.tb_frame.f_code.co_filename == sub,
            'FrameSummary': summary.filename == sub,
            'a warning': udimp_frames.warn()[0].filename == file,
            'getsourcefile': inspect.getsourcefile(udimp_frames.warn) == file,
            'getfile': inspect.getfile(udimp_frames.warn) == file,
            'repr': 'file "' + file + '", line' in repr(udimp_frames.warn.__code__)}


def a_formatted_traceback():
    import udimp_pkg.sub
    try:
        udimp_pkg.sub.boom()
    except ValueError:
        lines = traceback.format_exc().splitlines()
    return [shown(line) for line in lines[-3:]]


def a_formatted_warning():
    import udimp_frames
    w = udimp_frames.warn()[0]
    text = warnings.formatwarning(w.message, w.category, w.filename, w.lineno)
    return shown(text)


def a_skipped_file_prefix():
    import udimp_frames
    w = udimp_frames.warn_skipping()[0]
    return os.path.basename(w.filename)


def a_log_record():
    import udimp_frames
    record = udimp_frames.a_log_record()
    return (shown(record.pathname), record.filename, record.funcName, record.lineno)


def type_names_the_module():
    import udimp_frames
    return udimp_frames.T.__module__


def an_undecodable_file_beside_it():
    # An ASCII directory holding one file whose name is not UTF-8: a module
    # in it imports, and one that is not there is still an ImportError.
    beside = os.path.join(ROOT, 'beside')
    os.mkdir(beside)
    for name in (b'a\xff.py', b'z\xff.py'):
        with open(os.path.join(os.fsencode(beside), name), 'w') as f:
            f.write('')
    with open(os.path.join(beside, 'udimp_beside.py'), 'w') as f:
        f.write('X = 7\n')
    sys.path.insert(0, beside)
    importlib.invalidate_caches()
    try:
        import udimp_beside
        try:
            import udimp_absent
        except ModuleNotFoundError as exc:
            return (udimp_beside.X, str(exc))
    finally:
        sys.path.remove(beside)


def reload():
    import udimp_reload
    first = udimp_reload.X
    write('udimp_reload.py', 'X = 22\n')
    importlib.reload(udimp_reload)
    return (first, udimp_reload.X, shown(udimp_reload.__file__))


CASES = {
    'a module': a_module,
    'a package': a_package,
    'a submodule': a_submodule,
    'a namespace package': a_namespace_package,
    'importlib.util.find_spec': find_spec,
    'a traceback through such a module': a_traceback,
    'inspect.getsource': the_source,
    'f_globals is the module namespace': frame_globals,
    'warnings.warn from such a module': a_warning,
    'filenames are the module __file__': filenames_are_the_file,
    'traceback.format_exc': a_formatted_traceback,
    'warnings.formatwarning': a_formatted_warning,
    'skip_file_prefixes': a_skipped_file_prefix,
    'a log record': a_log_record,
    'type() in such a module names it': type_names_the_module,
    'importlib.reload': reload,
    'a directory holding an undecodable file name': an_undecodable_file_beside_it,
}


def outcome(fn):
    try:
        return fn()
    except Exception as exc:
        return '%s: %s' % (type(exc).__name__, exc)


def run():
    try:
        os.mkdir(DIR)
    except OSError as exc:
        if exc.errno != errno.EILSEQ:
            raise
        return {name: NOT_RUN for name in CASES}
    write('udimp_mod.py', MODULE)
    write('udimp_pkg/__init__.py', PACKAGE)
    write('udimp_pkg/sub.py', SUBMODULE)
    write('udimp_ns/part.py', NAMESPACE_PART)
    write('udimp_spec.py', MODULE)
    write('udimp_frames.py', FRAMES)
    write('udimp_reload.py', 'X = 1\n')
    entry = os.fsdecode(DIR)
    sys.path.insert(0, entry)
    importlib.invalidate_caches()
    try:
        return {name: outcome(fn) for name, fn in CASES.items()}
    finally:
        sys.path.remove(entry)
        for name in list(sys.modules):
            if name.startswith('udimp_'):
                del sys.modules[name]


try:
    ACTUAL = run()
finally:
    shutil.rmtree(os.fsencode(ROOT), ignore_errors=True)

EXPECTED = {'a module': (42,
                         "'ROOT/undec\\udcff/udimp_mod.py'",
                         "'ROOT/undec\\udcff/udimp_mod.py'",
                         'SourceFileLoader'),
            'a package': (1, "'ROOT/undec\\udcff/udimp_pkg/__init__.py'", ["'ROOT/undec\\udcff/udimp_pkg'"]),
            'a submodule': (2,
                            "'ROOT/undec\\udcff/udimp_pkg/sub.py'",
                            "'ROOT/undec\\udcff/udimp_pkg/__pycache__/sub.TAG.pyc'"),
            'a namespace package': (3, None, ["'ROOT/undec\\udcff/udimp_ns'"]),
            'importlib.util.find_spec': ("'ROOT/undec\\udcff/udimp_spec.py'", True),
            'a traceback through such a module': ('boom', 4, 'raise ValueError("boom")'),
            'inspect.getsource': 'def frame_globals():',
            'f_globals is the module namespace': True,
            'warnings.warn from such a module': [('UserWarning', 'careful', 11)],
            'filenames are the module __file__': {'co_filename': True,
                                                  'a method': True,
                                                  'a lambda': True,
                                                  'getattr': True,
                                                  'a frame': True,
                                                  'a traceback': True,
                                                  'FrameSummary': True,
                                                  'a warning': True,
                                                  'getsourcefile': True,
                                                  'getfile': True,
                                                  'repr': True},
            'traceback.format_exc': ['\'  File "ROOT/undec\\udcff/udimp_pkg/sub.py", line 4, in boom\'',
                                     '\'    raise ValueError("boom")\'',
                                     "'ValueError: boom'"],
            'warnings.formatwarning': '"ROOT/undec\\udcff/udimp_frames.py:11: UserWarning: careful\\n  '
                                      'warnings.warn(\'careful\', UserWarning)\\n"',
            'skip_file_prefixes': 'import_from_an_undecodable_directory.py',
            'a log record': ("'ROOT/undec\\udcff/udimp_frames.py'", 'udimp_frames.py', 'a_log_record', 31),
            'type() in such a module names it': 'udimp_frames',
            'importlib.reload': (1, 22, "'ROOT/undec\\udcff/udimp_reload.py'"),
            'a directory holding an undecodable file name': (7, "No module named 'udimp_absent'")}


def mismatches():
    return [name + ' ' + str(got) for name, got in RESULTS.items() if got is not True]


for _name, _got in ACTUAL.items():
    if _got == NOT_RUN:
        RESULTS[_name] = True
        continue
    _want = EXPECTED.get(_name, '<no expectation>')
    RESULTS[_name] = (_got == _want) or ('got: ' + repr(_got)[:200] + ' want: ' + repr(_want)[:200])


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        pprint.pprint(ACTUAL, width=100, sort_dicts=False)
    else:
        for name, got in RESULTS.items():
            note = ' (' + NOT_RUN + ')' if ACTUAL[name] == NOT_RUN else ''
            if got is True:
                print('OK', name + note)
            else:
                print('FAIL', name, got)
