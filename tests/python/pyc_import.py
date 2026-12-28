"""``import x`` finds ``x.pyc``, or a package's ``__init__.pyc``, with no
source beside it, as CPython's import does.

A Grail .pyc loads (importlib.machinery.SourcelessFileLoader), but Grail's
own import system looked for source files only: a module or package of .pyc
files on sys.path was not found, or was taken for a namespace package.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import contextlib
import importlib
import importlib.util
import os
import runpy
import sys
import tempfile
from importlib import _bootstrap_external


def _write_pyc(path, source):
    data = _bootstrap_external._code_to_timestamp_pyc(
        compile(source, path[:-1], 'exec'))
    with open(path, 'wb') as f:
        f.write(data)


@contextlib.contextmanager
def _on_path(files):
    """A directory holding ``files`` (name -> source; a .pyc name is
    written compiled), first on sys.path, and every module it holds
    forgotten afterwards."""
    with tempfile.TemporaryDirectory() as root:
        for name, source in files.items():
            path = os.path.join(root, name)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            if name.endswith('.pyc'):
                _write_pyc(path, source)
            else:
                with open(path, 'w') as f:
                    f.write(source)
        sys.path.insert(0, root)
        importlib.invalidate_caches()
        before = set(sys.modules)
        try:
            yield root
        finally:
            sys.path.remove(root)
            for name in set(sys.modules) - before:
                del sys.modules[name]


def _outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def check_a_bare_pyc_imports():
    with _on_path({'pycimp_a.pyc': 'x = 6 * 7\n'}):
        import pycimp_a
        return [pycimp_a.x, type(pycimp_a.__loader__).__name__,
                os.path.basename(pycimp_a.__file__),
                os.path.basename(pycimp_a.__cached__),
                os.path.basename(pycimp_a.__spec__.origin),
                pycimp_a.__spec__.has_location,
                'pycimp_a' in sys.modules]


def check_a_package_of_pycs_imports():
    with _on_path({
            'pycimp_pkg/__init__.pyc': 'from . import sub\nfrom ._impl import f\n',
            'pycimp_pkg/sub.pyc': 'name = __name__\n',
            'pycimp_pkg/_impl.pyc': 'def f():\n    return __package__\n'}):
        import pycimp_pkg
        import pycimp_pkg.sub
        from pycimp_pkg import _impl
        return [pycimp_pkg.sub.name, pycimp_pkg.f(), _impl.f(),
                type(pycimp_pkg.__loader__).__name__,
                [os.path.basename(p) for p in pycimp_pkg.__path__],
                pycimp_pkg.__package__, pycimp_pkg.sub.__package__,
                type(pycimp_pkg.sub.__loader__).__name__]


def check_dotted_pycs_import_cold():
    with _on_path({
            'pycimp_cold/__init__.pyc': 'x = 1\n',
            'pycimp_cold/inner/__init__.pyc': 'from . import leaf as eager\n',
            'pycimp_cold/inner/leaf.pyc': 'v = 3\n'}):
        import pycimp_cold.inner.leaf
        from pycimp_cold.inner import leaf
        return [pycimp_cold.x, pycimp_cold.inner.leaf.v,
                leaf is pycimp_cold.inner.eager,
                type(pycimp_cold.__loader__).__name__,
                type(pycimp_cold.inner.__loader__).__name__,
                type(leaf.__loader__).__name__,
                pycimp_cold.inner.__spec__.submodule_search_locations
                is not None]


def check_import_module_and_find_spec():
    with _on_path({'pycimp_b.pyc': 'y = "b"\n'}):
        spec = importlib.util.find_spec('pycimp_b')
        found = [type(spec.loader).__name__, os.path.basename(spec.origin),
                 os.path.basename(spec.cached), spec.parent]
        module = importlib.import_module('pycimp_b')
        return found + [module.y]


def check_run_module():
    with _on_path({'pycimp_run.pyc': 'result = __name__ + " ran"\n'}):
        ns = runpy.run_module('pycimp_run', run_name='__main__')
        return [ns['result'], os.path.basename(ns['__file__']),
                type(ns['__loader__']).__name__]


def check_source_beats_bytecode():
    with _on_path({'pycimp_c.py': 'where = "source"\n',
                   'pycimp_c.pyc': 'where = "bytecode"\n'}):
        import pycimp_c
        return [pycimp_c.where, type(pycimp_c.__loader__).__name__]


def check_a_failing_body_is_not_left_imported():
    with _on_path({'pycimp_d.pyc': 'started = True\n1 / 0\n'}):
        first = _outcome(lambda: importlib.import_module('pycimp_d'))
        left = 'pycimp_d' in sys.modules
        second = _outcome(lambda: importlib.import_module('pycimp_d'))
        return [first, left, second]


def check_a_bad_pyc_names_the_reason():
    with tempfile.TemporaryDirectory() as root:
        with open(os.path.join(root, 'pycimp_bad.pyc'), 'wb') as f:
            f.write(b'\x00\x01\x02\x03' + b'\0' * 12)
        sys.path.insert(0, root)
        importlib.invalidate_caches()
        try:
            try:
                import pycimp_bad
                return 'imported'
            except ImportError as e:
                return [type(e).__name__, str(e), e.name,
                        os.path.basename(e.path)]
        finally:
            sys.path.remove(root)
            sys.modules.pop('pycimp_bad', None)


def check_a_missing_module_is_still_missing():
    with _on_path({'pycimp_e/readme.txt': 'not a module\n'}):
        return _outcome(lambda: importlib.import_module('pycimp_absent'))


def _results():
    checks = {
        'a_bare_pyc_imports': check_a_bare_pyc_imports,
        'a_package_of_pycs_imports': check_a_package_of_pycs_imports,
        'dotted_pycs_import_cold': check_dotted_pycs_import_cold,
        'import_module_and_find_spec': check_import_module_and_find_spec,
        'run_module': check_run_module,
        'source_beats_bytecode': check_source_beats_bytecode,
        'a_failing_body_is_not_left_imported':
            check_a_failing_body_is_not_left_imported,
        'a_bad_pyc_names_the_reason': check_a_bad_pyc_names_the_reason,
        'a_missing_module_is_still_missing':
            check_a_missing_module_is_still_missing,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'a_bare_pyc_imports': [42, 'SourcelessFileLoader', 'pycimp_a.pyc', 'pycimp_a.pyc', 'pycimp_a.pyc', True, True],
    'a_package_of_pycs_imports': ['pycimp_pkg.sub', 'pycimp_pkg', 'pycimp_pkg', 'SourcelessFileLoader', ['pycimp_pkg'], 'pycimp_pkg', 'pycimp_pkg', 'SourcelessFileLoader'],
    'dotted_pycs_import_cold': [1, 3, True, 'SourcelessFileLoader', 'SourcelessFileLoader', 'SourcelessFileLoader', True],
    'import_module_and_find_spec': ['SourcelessFileLoader', 'pycimp_b.pyc', 'pycimp_b.pyc', '', 'b'],
    'run_module': ['__main__ ran', 'pycimp_run.pyc', 'SourcelessFileLoader'],
    'source_beats_bytecode': ['source', 'SourceFileLoader'],
    'a_failing_body_is_not_left_imported': ['ZeroDivisionError: division by zero', False, 'ZeroDivisionError: division by zero'],
    'a_bad_pyc_names_the_reason': ['ImportError', "bad magic number in 'pycimp_bad': b'\\x00\\x01\\x02\\x03'", 'pycimp_bad', 'pycimp_bad.pyc'],
    'a_missing_module_is_still_missing': "ModuleNotFoundError: No module named 'pycimp_absent'",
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
