"""A .pyc is written, as CPython writes one: py_compile compiles a source file
to its __pycache__ .pyc, SourceFileLoader's get_code reads that .pyc while it
is current and writes it after compiling the source, and PyZipFile.writepy
stores it.

Grail's .pyc is CPython's 16-byte header followed by marshal.dumps(code)
(pyc_sourceless_loader.py), and SourceLoader is CPython's
(importlib._bootstrap_external).  Grail's own import compiles a module's
source itself and writes no .pyc, so its sys.dont_write_bytecode is True;
these checks set it themselves, and put it back.

Before this, SourceFileLoader had no source_to_code, path_stats or set_data,
so py_compile.compile raised, and get_code compiled the source every time.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib.abc
import importlib.machinery
import importlib.util
import io
import os
import py_compile
import sys
import tempfile
import warnings
import zipfile
from importlib import _bootstrap_external
from unittest import mock

_SOURCE = b'where = "source"\nx = 6 * 7\n'


def _outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def _write(path, data):
    with open(path, 'wb') as f:
        f.write(data)


def _read(path):
    with open(path, 'rb') as f:
        return f.read()


def _header(data):
    return [data[:4] == importlib.util.MAGIC_NUMBER,
            int.from_bytes(data[4:8], 'little')]


def _module(root, name='srcmod', source=_SOURCE):
    path = os.path.join(root, name + '.py')
    _write(path, source)
    return path


def _run(code):
    ns = {}
    exec(code, ns)
    return ns.get('where'), ns.get('x')


class _DontWriteBytecode:
    def __init__(self, value):
        self.value = value

    def __enter__(self):
        self.saved = sys.dont_write_bytecode
        sys.dont_write_bytecode = self.value

    def __exit__(self, *exc):
        sys.dont_write_bytecode = self.saved


def check_py_compile_writes_a_timestamp_pyc():
    with tempfile.TemporaryDirectory() as root:
        source = _module(root)
        os.utime(source, (1234567, 1234567))
        cfile = py_compile.compile(source, doraise=True)
        data = _read(cfile)
        loader = importlib.machinery.SourcelessFileLoader('srcmod', cfile)
        code = loader.get_code('srcmod')
        return [cfile == importlib.util.cache_from_source(source),
                os.path.basename(os.path.dirname(cfile)),
                _header(data),
                int.from_bytes(data[8:12], 'little'),
                int.from_bytes(data[12:16], 'little') == len(_SOURCE),
                code.co_filename == source, _run(code)]


def check_py_compile_writes_hash_pycs():
    out = []
    with tempfile.TemporaryDirectory() as root:
        source = _module(root)
        for mode in (py_compile.PycInvalidationMode.CHECKED_HASH,
                     py_compile.PycInvalidationMode.UNCHECKED_HASH):
            data = _read(py_compile.compile(source, invalidation_mode=mode))
            out.append([mode.name, _header(data),
                        data[8:16] == importlib.util.source_hash(_SOURCE)])
    return out


def check_py_compile_cfile_dfile_and_errors():
    with tempfile.TemporaryDirectory() as root:
        source = _module(root)
        cfile = os.path.join(root, 'out', 'named.pyc')
        got = py_compile.compile(source, cfile=cfile, dfile='shown.py',
                                 doraise=True)
        loader = importlib.machinery.SourcelessFileLoader('named', cfile)
        code = loader.get_code('named')
        bad = _module(root, 'bad', b'def f(:\n    pass\n')
        try:
            py_compile.compile(bad, doraise=True)
            raised = 'no error'
        except py_compile.PyCompileError as e:
            raised = [type(e).__name__, e.exc_type_name, e.file == bad]
        stderr = io.StringIO()
        with mock.patch('sys.stderr', stderr):
            quietly = py_compile.compile(bad)
        return [got == cfile, code.co_filename, _run(code), raised, quietly,
                stderr.getvalue().startswith('  File'),
                os.path.exists(importlib.util.cache_from_source(bad))]


def check_source_to_code_and_path_stats():
    with tempfile.TemporaryDirectory() as root:
        source = _module(root)
        loader = importlib.machinery.SourceFileLoader('srcmod', source)
        stats = loader.path_stats(source)
        code = loader.source_to_code(_SOURCE, 'given.py')
        again = loader.source_to_code(_SOURCE.decode(), source, _optimize=-1)
        return [sorted(stats), stats['size'],
                stats['mtime'] == os.stat(source).st_mtime,
                code.co_filename, _run(code), _run(again),
                _outcome(lambda: loader.path_stats(
                    os.path.join(root, 'missing.py')))[:17]]


def check_set_data_makes_directories_and_fails_silently():
    with tempfile.TemporaryDirectory() as root:
        loader = importlib.machinery.SourceFileLoader(
            'srcmod', os.path.join(root, 'srcmod.py'))
        deep = os.path.join(root, 'a', 'b', 'data.bin')
        first = loader.set_data(deep, b'payload')
        _write(os.path.join(root, 'plain'), b'')
        blocked = os.path.join(root, 'plain', 'sub', 'data.bin')
        second = loader.set_data(blocked, b'payload', _mode=0o600)
        return [first, _read(deep), second, os.path.exists(blocked),
                sorted(os.listdir(root))]


def check_get_code_reads_a_current_pyc():
    with tempfile.TemporaryDirectory() as root:
        source = _module(root)
        os.utime(source, (1234567, 1234567))
        cache = importlib.util.cache_from_source(source)
        os.mkdir(os.path.dirname(cache))
        other = compile('where = "bytecode"\nx = 0\n', source, 'exec')
        _write(cache, _bootstrap_external._code_to_timestamp_pyc(
            other, 1234567, len(_SOURCE)))
        loader = importlib.machinery.SourceFileLoader('srcmod', source)
        with _DontWriteBytecode(True):
            current = _run(loader.get_code('srcmod'))
            os.utime(source, (1234568, 1234568))
            stale = _run(loader.get_code('srcmod'))
        return [current, stale,
                int.from_bytes(_read(cache)[8:12], 'little')]


def check_get_code_writes_the_pyc_unless_told_not_to():
    with tempfile.TemporaryDirectory() as root:
        source = _module(root)
        os.utime(source, (1234567, 1234567))
        cache = importlib.util.cache_from_source(source)
        loader = importlib.machinery.SourceFileLoader('srcmod', source)
        with _DontWriteBytecode(True):
            _run(loader.get_code('srcmod'))
        not_written = os.path.exists(cache)
        with _DontWriteBytecode(False):
            result = _run(loader.get_code('srcmod'))
        data = _read(cache)
        return [not_written, result, _header(data),
                int.from_bytes(data[8:12], 'little'),
                int.from_bytes(data[12:16], 'little') == len(_SOURCE),
                _run(importlib.machinery.SourcelessFileLoader(
                    'srcmod', cache).get_code('srcmod'))]


def check_get_code_rewrites_a_bad_pyc():
    out = []
    with tempfile.TemporaryDirectory() as root:
        source = _module(root)
        cache = importlib.util.cache_from_source(source)
        loader = importlib.machinery.SourceFileLoader('srcmod', source)
        for name, spoil in [('bad magic', lambda bc: b'\0\0\0\0' + bc[4:]),
                            ('empty', lambda bc: b''),
                            ('partial header', lambda bc: bc[:11]),
                            ('bad flags', lambda bc: bc[:4] + b'\4\0\0\0'
                                                     + bc[8:])]:
            py_compile.compile(source)
            _write(cache, spoil(_read(cache)))
            with _DontWriteBytecode(False):
                result = _run(loader.get_code('srcmod'))
            out.append([name, result, _header(_read(cache))])
    return out


def check_hash_based_pycs_are_checked_as_the_flags_say():
    out = []
    with tempfile.TemporaryDirectory() as root:
        source = _module(root, source=b'state = "old"\n')
        loader = importlib.machinery.SourceFileLoader('srcmod', source)
        for mode, setting in [('CHECKED_HASH', 'default'),
                              ('CHECKED_HASH', 'never'),
                              ('UNCHECKED_HASH', 'default'),
                              ('UNCHECKED_HASH', 'always')]:
            _write(source, b'state = "old"\n')
            os.utime(source, (50, 50))
            py_compile.compile(
                source, invalidation_mode=py_compile.PycInvalidationMode[mode])
            _write(source, b'state = "new"\n')
            os.utime(source, (50, 50))
            with mock.patch('_imp.check_hash_based_pycs', setting), \
                    _DontWriteBytecode(False):
                ns = {}
                exec(loader.get_code('srcmod'), ns)
            data = _read(importlib.util.cache_from_source(source))
            out.append([mode, setting, ns['state'], _header(data)[1],
                        data[8:16] == importlib.util.source_hash(
                            b'state = "new"\n')])
    return out


def check_abc_source_loader_reads_and_writes_through_its_methods():
    calls = []
    with tempfile.TemporaryDirectory() as root:
        source = _module(root)
        os.utime(source, (1234567, 1234567))
        cache = importlib.util.cache_from_source(source)

        class Loader(importlib.abc.SourceLoader):
            def get_filename(self, fullname):
                return source

            def get_data(self, path):
                calls.append(['get_data', os.path.relpath(path, root) == 'srcmod.py'])
                return _read(path)

            def path_stats(self, path):
                calls.append(['path_stats'])
                return {'mtime': 1234567, 'size': len(_SOURCE)}

            def set_data(self, path, data):
                calls.append(['set_data', path == cache, _header(data)])
                os.makedirs(os.path.dirname(path), exist_ok=True)
                _write(path, data)

        loader = Loader()
        with _DontWriteBytecode(False):
            first = _run(loader.get_code('srcmod'))
            second = _run(loader.get_code('srcmod'))
        bare = type('Bare', (importlib.abc.SourceLoader,), {
            'get_filename': lambda self, n: source,
            'get_data': lambda self, p: _read(p)})()
        with _DontWriteBytecode(False):
            third = _run(bare.get_code('srcmod'))
        return [first, second, third, calls,
                _outcome(lambda: bare.path_stats(source))]


def check_a_subclass_override_is_what_get_code_calls():
    calls = []
    with tempfile.TemporaryDirectory() as root:
        source = _module(root)

        class Loader(importlib.machinery.SourceFileLoader):
            def path_stats(self, path):
                calls.append('path_stats')
                return super().path_stats(path)

            def set_data(self, path, data, *, _mode=0o666):
                calls.append(['set_data', _header(data)])

            def source_to_code(self, data, path, *, _optimize=-1):
                calls.append(['source_to_code', type(data).__name__])
                return super().source_to_code(data, path)

        loader = Loader('srcmod', source)
        with _DontWriteBytecode(False):
            result = _run(loader.get_code('srcmod'))
        return [result, calls,
                os.path.exists(importlib.util.cache_from_source(source))]


def check_file_loader_checks_the_name():
    with tempfile.TemporaryDirectory() as root:
        source = _module(root, 'fl_mod')

        class Loader(importlib.abc.FileLoader):
            def get_source(self, fullname):
                return 'attr = 42\n'

            def is_package(self, fullname):
                return False

        loader = Loader('fl_mod', source)
        try:
            with warnings.catch_warnings():
                warnings.simplefilter('ignore', DeprecationWarning)
                module = loader.load_module()
            loaded = [module.__name__, module.attr]
        finally:
            sys.modules.pop('fl_mod', None)
        return [loader.get_filename() == source,
                loader.get_filename(None) == source,
                loader.get_filename('fl_mod') == source,
                _outcome(lambda: loader.get_filename('other')),
                _outcome(lambda: loader.load_module('other')),
                loaded, loader == Loader('fl_mod', source),
                loader != Loader('other', source),
                hash(loader) == hash(Loader('fl_mod', source))]


def check_pyzipfile_writepy_stores_the_pyc():
    with tempfile.TemporaryDirectory() as root:
        source = _module(root, 'zmod')
        pkg = os.path.join(root, 'zpkg')
        os.mkdir(pkg)
        _write(os.path.join(pkg, '__init__.py'), b'')
        _write(os.path.join(pkg, 'sub.py'), b'y = 1\n')
        archive = os.path.join(root, 'out.zip')
        with zipfile.PyZipFile(archive, 'w') as zf:
            zf.writepy(source)
            zf.writepy(pkg)
            names = sorted(zf.namelist())
        with zipfile.ZipFile(archive) as zf:
            data = zf.read('zmod.pyc')
        cache = importlib.util.cache_from_source(source)
        return [names, _header(data), data == _read(cache)]


def check_pydoc_synopsis_of_a_sourceless_pyc():
    # test_pydoc's test_synopsis_sourceless, on a module of its own: Grail's
    # os is a built-in module class, with no .pyc to read.
    import pydoc
    with tempfile.TemporaryDirectory() as root:
        out = []
        for name, source in (('docmod', b'"""First line.\n\nMore.\n"""\nx = 1\n'),
                             ('nodocmod', b'x = 1\n')):
            path = _module(root, name, source)
            pyc = os.path.join(root, name + '.pyc')
            py_compile.compile(path, cfile=pyc, doraise=True)
            os.remove(path)
            out.append(pydoc.synopsis(pyc))
        return out


def _results():
    checks = {
        'py_compile_writes_a_timestamp_pyc':
            check_py_compile_writes_a_timestamp_pyc,
        'py_compile_writes_hash_pycs': check_py_compile_writes_hash_pycs,
        'py_compile_cfile_dfile_and_errors':
            check_py_compile_cfile_dfile_and_errors,
        'source_to_code_and_path_stats': check_source_to_code_and_path_stats,
        'set_data_makes_directories_and_fails_silently':
            check_set_data_makes_directories_and_fails_silently,
        'get_code_reads_a_current_pyc': check_get_code_reads_a_current_pyc,
        'get_code_writes_the_pyc_unless_told_not_to':
            check_get_code_writes_the_pyc_unless_told_not_to,
        'get_code_rewrites_a_bad_pyc': check_get_code_rewrites_a_bad_pyc,
        'hash_based_pycs_are_checked_as_the_flags_say':
            check_hash_based_pycs_are_checked_as_the_flags_say,
        'abc_source_loader_reads_and_writes_through_its_methods':
            check_abc_source_loader_reads_and_writes_through_its_methods,
        'a_subclass_override_is_what_get_code_calls':
            check_a_subclass_override_is_what_get_code_calls,
        'file_loader_checks_the_name': check_file_loader_checks_the_name,
        'pyzipfile_writepy_stores_the_pyc':
            check_pyzipfile_writepy_stores_the_pyc,
        'pydoc_synopsis_of_a_sourceless_pyc':
            check_pydoc_synopsis_of_a_sourceless_pyc,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'py_compile_writes_a_timestamp_pyc': [True, '__pycache__', [True, 0], 1234567, True, True, ('source', 42)],
    'py_compile_writes_hash_pycs': [['CHECKED_HASH', [True, 3], True], ['UNCHECKED_HASH', [True, 1], True]],
    'py_compile_cfile_dfile_and_errors': [True, 'shown.py', ('source', 42), ['PyCompileError', 'SyntaxError', True], None, True, False],
    'source_to_code_and_path_stats': [['mtime', 'size'], 27, True, 'given.py', ('source', 42), ('source', 42), 'FileNotFoundError'],
    'set_data_makes_directories_and_fails_silently': [None, b'payload', None, False, ['a', 'plain']],
    'get_code_reads_a_current_pyc': [('bytecode', 0), ('source', 42), 1234567],
    'get_code_writes_the_pyc_unless_told_not_to': [False, ('source', 42), [True, 0], 1234567, True, ('source', 42)],
    'get_code_rewrites_a_bad_pyc': [['bad magic', ('source', 42), [True, 0]], ['empty', ('source', 42), [True, 0]], ['partial header', ('source', 42), [True, 0]], ['bad flags', ('source', 42), [True, 0]]],
    'hash_based_pycs_are_checked_as_the_flags_say': [['CHECKED_HASH', 'default', 'new', 3, True], ['CHECKED_HASH', 'never', 'old', 3, False], ['UNCHECKED_HASH', 'default', 'old', 1, False], ['UNCHECKED_HASH', 'always', 'new', 1, True]],
    'abc_source_loader_reads_and_writes_through_its_methods': [('source', 42), ('source', 42), ('source', 42), [['path_stats'], ['get_data', False], ['get_data', True], ['set_data', True, [True, 0]], ['path_stats'], ['get_data', False]], 'OSError: '],
    'a_subclass_override_is_what_get_code_calls': [('source', 42), ['path_stats', ['source_to_code', 'bytes'], ['set_data', [True, 0]]], False],
    'file_loader_checks_the_name': [True, True, True, 'ImportError: loader for fl_mod cannot handle other', 'ImportError: loader for fl_mod cannot handle other', ['fl_mod', 42], True, True, True],
    'pyzipfile_writepy_stores_the_pyc': [['zmod.pyc', 'zpkg/__init__.pyc', 'zpkg/sub.pyc'], [True, 0], True],
    'pydoc_synopsis_of_a_sourceless_pyc': ['First line.', None],
}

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
