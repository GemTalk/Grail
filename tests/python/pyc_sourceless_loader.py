"""A .pyc file loads, as CPython's do: marshal stores a code object, and
importlib.machinery's SourcelessFileLoader imports a module from the file.

Grail has no bytecode.  A Grail .pyc is CPython's 16-byte header, with
CPython's magic number, followed by marshal.dumps(code), and Grail's marshal
stores a compile() result as the source and arguments that make it again.
So a .pyc Grail writes is not one CPython can run, and the reverse, but every
step a program takes to write or read one answers what CPython's does.

Before this, marshal.dumps(code) raised ValueError, BYTECODE_SUFFIXES was
empty and importlib.machinery had no SourcelessFileLoader.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib.abc
import importlib.machinery
import importlib.util
import marshal
import os
import sys
import tempfile
from importlib import _bootstrap_external

_SOURCE = '''\
"""A module made from a .pyc."""
x = 6 * 7
def f(n):
    return [n * i for i in range(3)]
class C:
    def m(self):
        return 'C.m'
'''


def _outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def check_marshal_round_trips_a_compiled_module():
    code = compile(_SOURCE, 'made.py', 'exec')
    again = marshal.loads(marshal.dumps(code))
    ns = {}
    exec(again, ns)
    # Not __doc__: exec() of source does not bind it yet (#3407).
    return [type(again) is type(code), again.co_filename, ns['x'], ns['f'](3),
            ns['C']().m()]


def check_marshal_round_trips_each_mode():
    out = []
    for source, mode in [('1 + 2', 'eval'), ('y = 5', 'single'),
                         ('z = 9', 'exec')]:
        code = marshal.loads(marshal.dumps(compile(source, '<m>', mode)))
        ns = {}
        out.append([mode, eval(code, ns), ns.get('y', ns.get('z'))])
    return out


def check_allow_code_false_refuses():
    code = compile('x = 1', '<m>', 'exec')
    data = marshal.dumps(code)
    return [_outcome(lambda: marshal.dumps(code, allow_code=False)),
            _outcome(lambda: marshal.loads(data, allow_code=False)),
            marshal.loads(marshal.dumps([1, 'a']), allow_code=False)]


def check_timestamp_pyc_header():
    code = compile(_SOURCE, 'made.py', 'exec')
    data = _bootstrap_external._code_to_timestamp_pyc(code, 1234567, 89)
    return [type(data).__name__,
            bytes(data[:4]) == importlib.util.MAGIC_NUMBER,
            _bootstrap_external.MAGIC_NUMBER == importlib.util.MAGIC_NUMBER,
            int.from_bytes(data[4:8], 'little'),
            int.from_bytes(data[8:12], 'little'),
            int.from_bytes(data[12:16], 'little'),
            _bootstrap_external._classify_pyc(data, 'made', {}),
            _outcome(lambda: _bootstrap_external._validate_timestamp_pyc(
                data, 1234567, 89, 'made', {})),
            _outcome(lambda: _bootstrap_external._validate_timestamp_pyc(
                data, 1234568, 89, 'made', {})),
            _outcome(lambda: _bootstrap_external._validate_timestamp_pyc(
                data, 1234567, 90, 'made', {}))]


def check_hash_pyc_header():
    code = compile(_SOURCE, 'made.py', 'exec')
    source_hash = importlib.util.source_hash(_SOURCE.encode())
    checked = _bootstrap_external._code_to_hash_pyc(code, source_hash)
    unchecked = _bootstrap_external._code_to_hash_pyc(code, source_hash,
                                                      checked=False)
    return [_bootstrap_external._classify_pyc(checked, 'made', {}),
            _bootstrap_external._classify_pyc(unchecked, 'made', {}),
            bytes(checked[8:16]) == source_hash,
            _outcome(lambda: _bootstrap_external._validate_hash_pyc(
                checked, source_hash, 'made', {})),
            _outcome(lambda: _bootstrap_external._validate_hash_pyc(
                checked, b'\0' * 8, 'made', {}))]


def check_classify_pyc_refusals():
    good = bytes(_bootstrap_external._code_to_timestamp_pyc(
        compile('x = 1', '<m>', 'exec')))
    return [_outcome(lambda: _bootstrap_external._classify_pyc(
                b'\x00\x01\x02\x03' + good[4:], 'made', {'name': 'made'})),
            _outcome(lambda: _bootstrap_external._classify_pyc(
                good[:10], 'made', {})),
            _outcome(lambda: _bootstrap_external._classify_pyc(
                good[:4] + b'\x04\x00\x00\x00' + good[8:], 'made', {}))]


def check_machinery_lists_the_bytecode_loader():
    machinery = importlib.machinery
    loaders = [(loader.__name__, suffixes) for loader, suffixes
               in _bootstrap_external._get_supported_file_loaders()
               if loader.__name__ != 'ExtensionFileLoader']
    return [machinery.BYTECODE_SUFFIXES, '.pyc' in machinery.all_suffixes(),
            sorted(machinery.__all__),
            _bootstrap_external.SourcelessFileLoader
            is machinery.SourcelessFileLoader,
            _bootstrap_external.AppleFrameworkLoader
            is machinery.AppleFrameworkLoader,
            issubclass(machinery.AppleFrameworkLoader,
                       machinery.ExtensionFileLoader),
            issubclass(machinery.SourcelessFileLoader,
                       importlib.abc.FileLoader),
            loaders]


def _write(path, data):
    with open(path, 'wb') as f:
        f.write(data)


def _pyc(source, path):
    return _bootstrap_external._code_to_timestamp_pyc(
        compile(source, path, 'exec'))


def _finder(root):
    machinery = importlib.machinery
    return machinery.FileFinder(
        root, (machinery.SourceFileLoader, machinery.SOURCE_SUFFIXES),
        (machinery.SourcelessFileLoader, machinery.BYTECODE_SUFFIXES))


def check_file_finder_imports_a_pyc():
    with tempfile.TemporaryDirectory() as root:
        path = os.path.join(root, 'pycmod.pyc')
        _write(path, _pyc(_SOURCE, path))
        spec = _finder(root).find_spec('pycmod')
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        loader = spec.loader
        return [type(loader).__name__, loader.name,
                os.path.basename(module.__file__),
                os.path.basename(module.__cached__),
                module.x, module.f(2), module.C().m(),
                loader.get_source('pycmod'), loader.is_package('pycmod'),
                loader == importlib.machinery.SourcelessFileLoader(
                    'pycmod', path),
                _outcome(lambda: loader.get_code('other'))]


def check_a_package_init_pyc_is_a_package():
    with tempfile.TemporaryDirectory() as root:
        pkg = os.path.join(root, 'pycpkg')
        os.mkdir(pkg)
        path = os.path.join(pkg, '__init__.pyc')
        _write(path, _pyc('name = __name__\n', path))
        spec = _finder(root).find_spec('pycpkg')
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return [type(spec.loader).__name__,
                spec.loader.is_package('pycpkg'), module.name,
                [os.path.basename(p)
                 for p in spec.submodule_search_locations]]


def check_source_beats_bytecode():
    with tempfile.TemporaryDirectory() as root:
        source = os.path.join(root, 'both.py')
        with open(source, 'w') as f:
            f.write('where = "source"\n')
        _write(os.path.join(root, 'both.pyc'),
               _pyc('where = "bytecode"\n', 'both.pyc'))
        spec = _finder(root).find_spec('both')
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return [type(spec.loader).__name__, module.where]


def check_bad_pycs_raise():
    out = []
    with tempfile.TemporaryDirectory() as root:
        for name, data in [
                ('notcode', bytes(_bootstrap_external._code_to_timestamp_pyc(
                    compile('', '<m>', 'exec')))[:16] + marshal.dumps(42)),
                ('badmagic', b'\x00\x01\x02\x03' + b'\x00' * 12),
                ('short', importlib.util.MAGIC_NUMBER + b'\x00\x00')]:
            path = os.path.join(root, name + '.pyc')
            _write(path, data)
            loader = importlib.machinery.SourcelessFileLoader(name, path)
            try:
                loader.get_code(name)
                out.append([name, 'no error'])
            except (ImportError, EOFError) as e:
                out.append([name, type(e).__name__,
                            str(e).replace(root + os.sep, ''),
                            getattr(e, 'name', None)])
    return out


def _results():
    checks = {
        'marshal_round_trips_a_compiled_module':
            check_marshal_round_trips_a_compiled_module,
        'marshal_round_trips_each_mode': check_marshal_round_trips_each_mode,
        'allow_code_false_refuses': check_allow_code_false_refuses,
        'timestamp_pyc_header': check_timestamp_pyc_header,
        'hash_pyc_header': check_hash_pyc_header,
        'classify_pyc_refusals': check_classify_pyc_refusals,
        'machinery_lists_the_bytecode_loader':
            check_machinery_lists_the_bytecode_loader,
        'file_finder_imports_a_pyc': check_file_finder_imports_a_pyc,
        'a_package_init_pyc_is_a_package':
            check_a_package_init_pyc_is_a_package,
        'source_beats_bytecode': check_source_beats_bytecode,
        'bad_pycs_raise': check_bad_pycs_raise,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'marshal_round_trips_a_compiled_module': [True, 'made.py', 42, [0, 3, 6], 'C.m'],
    'marshal_round_trips_each_mode': [['eval', 3, None], ['single', None, 5], ['exec', None, 9]],
    'allow_code_false_refuses': ['ValueError: marshalling code objects is disallowed', 'ValueError: unmarshalling code objects is disallowed', [1, 'a']],
    'timestamp_pyc_header': ['bytearray', True, True, 0, 1234567, 89, 0, None, "ImportError: bytecode is stale for 'made'", "ImportError: bytecode is stale for 'made'"],
    'hash_pyc_header': [3, 1, True, None, "ImportError: hash in bytecode doesn't match hash of source 'made'"],
    'classify_pyc_refusals': ["ImportError: bad magic number in 'made': b'\\x00\\x01\\x02\\x03'", "EOFError: reached EOF while reading pyc header of 'made'", "ImportError: invalid flags 4 in 'made'"],
    'machinery_lists_the_bytecode_loader': [['.pyc'], True, ['AppleFrameworkLoader', 'BYTECODE_SUFFIXES', 'BuiltinImporter', 'DEBUG_BYTECODE_SUFFIXES', 'EXTENSION_SUFFIXES', 'ExtensionFileLoader', 'FileFinder', 'FrozenImporter', 'ModuleSpec', 'NamespaceLoader', 'OPTIMIZED_BYTECODE_SUFFIXES', 'PathFinder', 'SOURCE_SUFFIXES', 'SourceFileLoader', 'SourcelessFileLoader', 'WindowsRegistryFinder', 'all_suffixes'], True, True, True, True, [('SourceFileLoader', ['.py']), ('SourcelessFileLoader', ['.pyc'])]],
    'file_finder_imports_a_pyc': ['SourcelessFileLoader', 'pycmod', 'pycmod.pyc', 'pycmod.pyc', 42, [0, 2, 4], 'C.m', None, False, True, 'ImportError: loader for pycmod cannot handle other'],
    'a_package_init_pyc_is_a_package': ['SourcelessFileLoader', True, 'pycpkg', ['pycpkg']],
    'source_beats_bytecode': ['SourceFileLoader', 'source'],
    'bad_pycs_raise': [['notcode', 'ImportError', "Non-code object in 'notcode.pyc'", 'notcode'], ['badmagic', 'ImportError', "bad magic number in 'badmagic': b'\\x00\\x01\\x02\\x03'", 'badmagic'], ['short', 'EOFError', "reached EOF while reading pyc header of 'short'", None]],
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
