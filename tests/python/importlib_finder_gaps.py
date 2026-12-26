"""Four small pieces of CPython's file import machinery that Grail lacked,
and the AttributeError context that the new module __getattr__ needs.

* FileFinder.invalidate_caches() resets ``_path_mtime`` to -1.  Grail's
  FileFinder caches nothing, but it keeps CPython's attribute.
* FileFinder.path_hook() takes '' as the current directory, as CPython's
  ``_path_isdir`` does, instead of refusing it as "only directories are
  supported".
* importlib._bootstrap_external._write_atomic, which CPython's py_compile
  writes a file by: a temporary file and os.replace, finishing a short write
  and removing the temporary file when it cannot.
* importlib.machinery.DEBUG_BYTECODE_SUFFIXES and OPTIMIZED_BYTECODE_SUFFIXES,
  deprecated since 3.12, warn and answer what BYTECODE_SUFFIXES holds.  That
  is a module __getattr__, so machinery has one now.
* An AttributeError escaping a module's __getattr__ gets the ``name`` and
  ``obj`` it did not supply, as CPython's PyObject_GetAttr gives every
  AttributeError, so its traceback still suggests a near name.  Grail gave
  them only to a class's __getattr__.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import os
import shutil
import sys
import tempfile
import traceback
import types
import warnings

import _pyio
from importlib import _bootstrap_external
from importlib import machinery

_DIR = tempfile.mkdtemp()


def _finder(path=''):
    return machinery.FileFinder(
        path, (machinery.SourceFileLoader, machinery.SOURCE_SUFFIXES))


def invalidate_caches_resets_path_mtime():
    finder = _finder()
    before = finder._path_mtime
    finder._path_mtime = 42
    finder.invalidate_caches()
    return [before, finder._path_mtime]


def path_hook_takes_the_empty_string():
    hook = machinery.FileFinder.path_hook(
        (machinery.SourceFileLoader, machinery.SOURCE_SUFFIXES))
    finder = hook('')
    return [hasattr(finder, 'find_spec'), finder.path == os.getcwd()]


def path_hook_still_refuses_a_file():
    path = os.path.join(_DIR, 'not_a_dir.txt')
    with open(path, 'w') as f:
        f.write('x')
    hook = machinery.FileFinder.path_hook(
        (machinery.SourceFileLoader, machinery.SOURCE_SUFFIXES))
    try:
        hook(path)
    except ImportError as e:
        return ['ImportError', str(e), e.path == path]
    finally:
        os.unlink(path)
    return 'no error'


def write_atomic_writes_the_file_and_nothing_else():
    path = os.path.join(_DIR, 'written.bin')
    _bootstrap_external._write_atomic(path, b'x' * 300)
    with open(path, 'rb') as f:
        data = f.read()
    left = sorted(os.listdir(_DIR))
    os.unlink(path)
    return [len(data), set(data) == {ord('x')}, left]


def write_atomic_replaces_an_existing_file():
    path = os.path.join(_DIR, 'replaced.bin')
    with open(path, 'wb') as f:
        f.write(b'old contents, longer than the new ones')
    _bootstrap_external._write_atomic(path, b'new')
    with open(path, 'rb') as f:
        data = f.read()
    os.unlink(path)
    return data


def write_atomic_applies_the_mode():
    path = os.path.join(_DIR, 'moded.bin')
    _bootstrap_external._write_atomic(path, b'abc', 0o600)
    mode = os.stat(path).st_mode & 0o777
    os.unlink(path)
    return oct(mode)


class _ShortWrites:
    """test_util's PatchAtomicWrites: os.write writes at most ``limit``
    bytes, or nothing at all after the first call when ``never``."""

    def __init__(self, limit, never=False):
        self.limit = limit
        self.never = never
        self.calls = 0

    def __enter__(self):
        self.old_write = os.write
        self.old_io = _bootstrap_external._io

        def write(fd, data):
            self.calls += 1
            if self.calls > 1 and self.never:
                return None
            return self.old_write(fd, data[:self.limit])

        os.write = write
        _bootstrap_external._io = _pyio
        return self

    def __exit__(self, *exc):
        os.write = self.old_write
        _bootstrap_external._io = self.old_io
        return False


def write_atomic_finishes_a_short_write():
    path = os.path.join(_DIR, 'short.bin')
    with _ShortWrites(100) as cm:
        _bootstrap_external._write_atomic(path, b'x' * 250)
    size = os.stat(path).st_size
    os.unlink(path)
    return [size, cm.calls > 1]


def write_atomic_cleans_up_when_it_cannot_finish():
    path = os.path.join(_DIR, 'never.bin')
    with _ShortWrites(100, never=True):
        try:
            _bootstrap_external._write_atomic(path, b'x' * 250)
        except OSError as e:
            raised = isinstance(e, OSError)
        else:
            raised = False
    return [raised, os.path.exists(path), sorted(os.listdir(_DIR))]


def deprecated_suffix_lists_warn():
    out = []
    for name in ('DEBUG_BYTECODE_SUFFIXES', 'OPTIMIZED_BYTECODE_SUFFIXES'):
        with warnings.catch_warnings(record=True) as w:
            warnings.simplefilter('always')
            value = getattr(machinery, name)
        out.append([name, value is machinery.BYTECODE_SUFFIXES,
                    [x.category.__name__ for x in w],
                    [str(x.message) for x in w]])
    return out


def an_unknown_name_is_still_an_attribute_error():
    try:
        machinery.NO_SUCH_NAME
    except AttributeError as e:
        return str(e)
    return 'no error'


def _last_line(e):
    return traceback.format_exception_only(e)[-1].strip()


def a_module_getattr_error_names_the_attribute():
    m = types.ModuleType('grail_ifg_mod')
    m.SourceFileLoader = 1

    def hook(name):
        raise AttributeError(f'module {m.__name__!r} has no attribute {name!r}')

    m.__getattr__ = hook
    try:
        m.SourceFileLoadr
    except AttributeError as e:
        return [e.name, e.obj is m, _last_line(e)]
    return 'no error'


def a_misspelled_machinery_name_is_suggested():
    try:
        machinery.SourceFileLoadr
    except AttributeError as e:
        return [e.name, e.obj is machinery, _last_line(e)]
    return 'no error'


def _results():
    out = {}
    checks = {
        'invalidate_caches_resets_path_mtime':
            invalidate_caches_resets_path_mtime,
        'path_hook_takes_the_empty_string': path_hook_takes_the_empty_string,
        'path_hook_still_refuses_a_file': path_hook_still_refuses_a_file,
        'write_atomic_writes_the_file_and_nothing_else':
            write_atomic_writes_the_file_and_nothing_else,
        'write_atomic_replaces_an_existing_file':
            write_atomic_replaces_an_existing_file,
        'write_atomic_applies_the_mode': write_atomic_applies_the_mode,
        'write_atomic_finishes_a_short_write':
            write_atomic_finishes_a_short_write,
        'write_atomic_cleans_up_when_it_cannot_finish':
            write_atomic_cleans_up_when_it_cannot_finish,
        'deprecated_suffix_lists_warn': deprecated_suffix_lists_warn,
        'an_unknown_name_is_still_an_attribute_error':
            an_unknown_name_is_still_an_attribute_error,
        'a_module_getattr_error_names_the_attribute':
            a_module_getattr_error_names_the_attribute,
        'a_misspelled_machinery_name_is_suggested':
            a_misspelled_machinery_name_is_suggested,
    }
    try:
        for name, check in checks.items():
            try:
                out[name] = check()
            except Exception as e:
                out[name] = 'raised %s: %s' % (type(e).__name__, e)
    finally:
        shutil.rmtree(_DIR, ignore_errors=True)
    return out


EXPECTED = {
    'invalidate_caches_resets_path_mtime': [-1, -1],
    'path_hook_takes_the_empty_string': [True, True],
    'path_hook_still_refuses_a_file': ['ImportError', 'only directories are supported', True],
    'write_atomic_writes_the_file_and_nothing_else': [300, True, ['written.bin']],
    'write_atomic_replaces_an_existing_file': b'new',
    'write_atomic_applies_the_mode': '0o600',
    'write_atomic_finishes_a_short_write': [250, True],
    'write_atomic_cleans_up_when_it_cannot_finish': [True, False, []],
    'deprecated_suffix_lists_warn': [['DEBUG_BYTECODE_SUFFIXES', True, ['DeprecationWarning'], ['importlib.machinery.DEBUG_BYTECODE_SUFFIXES is deprecated; use importlib.machinery.BYTECODE_SUFFIXES instead.']], ['OPTIMIZED_BYTECODE_SUFFIXES', True, ['DeprecationWarning'], ['importlib.machinery.OPTIMIZED_BYTECODE_SUFFIXES is deprecated; use importlib.machinery.BYTECODE_SUFFIXES instead.']]],
    'an_unknown_name_is_still_an_attribute_error': "module 'importlib.machinery' has no attribute 'NO_SUCH_NAME'",
    'a_module_getattr_error_names_the_attribute': ['SourceFileLoadr', True, "AttributeError: module 'grail_ifg_mod' has no attribute 'SourceFileLoadr'. Did you mean: 'SourceFileLoader'?"],
    'a_misspelled_machinery_name_is_suggested': ['SourceFileLoadr', True, "AttributeError: module 'importlib.machinery' has no attribute 'SourceFileLoadr'. Did you mean: 'SourceFileLoader'?"],
}

# One run: _results() removes the directory it made.
_OUT = _results()

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _OUT.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _OUT.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
