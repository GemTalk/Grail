"""A .pyc in a zip archive imports, as CPython's does.

zipimport refused every .pyc, as Grail could not run CPython bytecode: a
module with only a .pyc in the archive failed to load, and one with both
always ran its source.  A Grail .pyc (importlib._bootstrap_external's .pyc
helpers) loads, and the archive's rules are CPython's: bytecode first, kept
only while its timestamp and size, or its hash, still match the source
beside it.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib.util
import os
import sys
import tempfile
import time
import zipimport
import zipfile
from importlib import _bootstrap_external

_DATE = (2020, 1, 2, 3, 4, 6)
_MTIME = int(time.mktime(_DATE + (-1, -1, -1)))


def _outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def _archive(root, members):
    path = os.path.join(root, 'archive.zip')
    with zipfile.ZipFile(path, 'w') as z:
        for name, data in members.items():
            info = zipfile.ZipInfo(name, _DATE)
            z.writestr(info, data)
    return path


def _pyc(source, filename, mtime=0, size=0):
    return bytes(_bootstrap_external._code_to_timestamp_pyc(
        compile(source, filename, 'exec'), mtime, size))


def _load(archive, name):
    importer = zipimport.zipimporter(archive)
    spec = importer.find_spec(name)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return importer, spec, module


def check_a_pyc_alone_imports():
    with tempfile.TemporaryDirectory() as root:
        archive = _archive(root, {
            'pycmod.pyc': _pyc('x = 6 * 7\ndef f():\n    return "f"\n',
                               'pycmod.py')})
        importer, spec, module = _load(archive, 'pycmod')
        return [module.x, module.f(), importer.get_source('pycmod'),
                importer.is_package('pycmod'),
                type(importer.get_code('pycmod')).__name__,
                os.path.basename(module.__file__)]


def check_a_package_init_pyc_imports():
    with tempfile.TemporaryDirectory() as root:
        archive = _archive(root, {
            'pycpkg/__init__.pyc': _pyc('name = __name__\n',
                                        'pycpkg/__init__.py'),
            'pycpkg/sub.py': 'where = "sub"\n'})
        importer, spec, module = _load(archive, 'pycpkg')
        sub = zipimport.zipimporter(os.path.join(archive, 'pycpkg'))
        return [module.name, importer.is_package('pycpkg'),
                spec.submodule_search_locations is not None,
                sub.get_source('sub')]


def check_bytecode_with_a_matching_timestamp_wins():
    source = 'where = "source"\n'
    with tempfile.TemporaryDirectory() as root:
        archive = _archive(root, {
            'both.py': source,
            'both.pyc': _pyc('where = "bytecode"\n', 'both.py',
                             _MTIME, len(source))})
        return _load(archive, 'both')[2].where


def check_a_stale_timestamp_falls_back_to_source():
    out = []
    source = 'where = "source"\n'
    for mtime, size in [(_MTIME + 10, len(source)), (_MTIME, len(source) + 1),
                        (0, 0)]:
        with tempfile.TemporaryDirectory() as root:
            archive = _archive(root, {
                'both.py': source,
                'both.pyc': _pyc('where = "bytecode"\n', 'both.py',
                                 mtime, size)})
            out.append(_load(archive, 'both')[2].where)
    return out


def check_a_hash_pyc_is_checked_against_source():
    out = []
    source = 'where = "source"\n'
    good = importlib.util.source_hash(source.encode())
    for source_hash, checked in [(good, True), (b'\0' * 8, True),
                                 (b'\0' * 8, False)]:
        data = bytes(_bootstrap_external._code_to_hash_pyc(
            compile('where = "bytecode"\n', 'both.py', 'exec'),
            source_hash, checked))
        with tempfile.TemporaryDirectory() as root:
            archive = _archive(root, {'both.py': source, 'both.pyc': data})
            out.append(_load(archive, 'both')[2].where)
    return out


def check_a_bad_pyc_alone_names_the_reason():
    out = []
    for name, data in [('badmagic', b'\x00\x01\x02\x03' + b'\0' * 12),
                       ('badflags', importlib.util.MAGIC_NUMBER
                        + b'\x04\0\0\0' + b'\0' * 8)]:
        with tempfile.TemporaryDirectory() as root:
            archive = _archive(root, {name + '.pyc': data})
            importer = zipimport.zipimporter(archive)
            out.append(_outcome(lambda: importer.get_code(name)))
    return out


def check_a_non_code_payload_is_refused():
    with tempfile.TemporaryDirectory() as root:
        import marshal
        data = _pyc('', 'm.py')[:16] + marshal.dumps(42)
        archive = _archive(root, {'notcode.pyc': data})
        importer = zipimport.zipimporter(archive)
        return _outcome(lambda: importer.get_code('notcode')).replace(
            root + os.sep, '')


def check_sys_path_imports_from_the_archive():
    with tempfile.TemporaryDirectory() as root:
        archive = _archive(root, {
            'zippedpyc.pyc': _pyc('value = "from the archive"\n',
                                  'zippedpyc.py')})
        sys.path.insert(0, archive)
        try:
            import zippedpyc
            return [zippedpyc.value,
                    type(zippedpyc.__loader__).__name__]
        finally:
            sys.path.remove(archive)
            sys.modules.pop('zippedpyc', None)


def _results():
    checks = {
        'a_pyc_alone_imports': check_a_pyc_alone_imports,
        'a_package_init_pyc_imports': check_a_package_init_pyc_imports,
        'bytecode_with_a_matching_timestamp_wins':
            check_bytecode_with_a_matching_timestamp_wins,
        'a_stale_timestamp_falls_back_to_source':
            check_a_stale_timestamp_falls_back_to_source,
        'a_hash_pyc_is_checked_against_source':
            check_a_hash_pyc_is_checked_against_source,
        'a_bad_pyc_alone_names_the_reason':
            check_a_bad_pyc_alone_names_the_reason,
        'a_non_code_payload_is_refused': check_a_non_code_payload_is_refused,
        'sys_path_imports_from_the_archive':
            check_sys_path_imports_from_the_archive,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'a_pyc_alone_imports': [42, 'f', None, False, 'code', 'pycmod.pyc'],
    'a_package_init_pyc_imports': ['pycpkg', True, True, 'where = "sub"\n'],
    'bytecode_with_a_matching_timestamp_wins': 'bytecode',
    'a_stale_timestamp_falls_back_to_source': ['source', 'source', 'source'],
    'a_hash_pyc_is_checked_against_source': ['bytecode', 'source', 'bytecode'],
    'a_bad_pyc_alone_names_the_reason': ["ZipImportError: module load failed: bad magic number in 'badmagic': b'\\x00\\x01\\x02\\x03'", "ZipImportError: module load failed: invalid flags 4 in 'badflags'"],
    'a_non_code_payload_is_refused': "TypeError: compiled module 'archive.zip/notcode.pyc' is not a code object",
    'sys_path_imports_from_the_archive': ['from the archive', 'zipimporter'],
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
