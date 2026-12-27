"""importlib.machinery.SourceFileLoader decodes source as PEP 263 says, and
keeps the deprecated load_module.

CPython's ``SourceLoader.get_source`` decodes a file's bytes with
``importlib.util.decode_source``: a UTF-8 BOM or a coding cookie on the first
or second line picks the encoding, a BOM with a cookie that is not UTF-8 is a
SyntaxError, and newlines are universal.  ``get_code`` and so ``exec_module``
compile that source.  Grail's loader decoded every file as UTF-8, so a Latin-1
module, a BOM and a cookie on line two all failed.

``load_module`` is deprecated but still there in 3.14: ``FileLoader`` checks
the name and hands over to ``importlib._bootstrap._load_module_shim``, which
warns, then loads the module into ``sys.modules`` or re-executes the one there.
Grail's loader had none.  test_importlib's ``EncodingTestPEP302`` and
``LineEndingTestPEP302`` load through it.

The loader the import system gives a module (Grail's own) decodes its
``get_source`` the same way: it decoded UTF-8 only, so a BOM came back as
three characters and a CRLF file kept its carriage returns.
Its repr is CPython's, object's, where Grail's named the module's path.

Each check prints OK when Grail does what CPython 3.14 does; run this file
under CPython to see the expected output.
"""

import codecs
import importlib
import importlib.machinery
import importlib.util
import os
import shutil
import sys
import tempfile
import warnings

ROOT = tempfile.mkdtemp()
SOURCE_LINE = "\u00fc = '\u00c9'\n"


def _loader(name, data):
    path = os.path.join(ROOT, name + '.py')
    with open(path, 'wb') as f:
        f.write(data)
    return importlib.machinery.SourceFileLoader(name, path)


def _exec(loader):
    module = type(sys)(loader.name)
    module.__spec__ = importlib.util.spec_from_loader(loader.name, loader)
    loader.exec_module(module)
    return module


def _cookie(encoding):
    return b'# coding=' + encoding.encode('ascii') + b'\n'


def get_source_of_a_utf8_file_is_its_text():
    loader = _loader('zz_sld_utf8', SOURCE_LINE.encode('utf-8'))
    return loader.get_source(loader.name) == SOURCE_LINE


def get_source_drops_a_bom():
    loader = _loader('zz_sld_bom', codecs.BOM_UTF8 + SOURCE_LINE.encode('utf-8'))
    return loader.get_source(loader.name) == SOURCE_LINE


def get_source_follows_a_cookie_on_the_first_line():
    loader = _loader('zz_sld_first',
                     _cookie('latin-1') + SOURCE_LINE.encode('latin-1'))
    return loader.get_source(loader.name) == '# coding=latin-1\n' + SOURCE_LINE


def get_source_follows_a_cookie_on_the_second_line():
    loader = _loader('zz_sld_second', b'#!/usr/bin/python\n'
                     + _cookie('latin-1') + SOURCE_LINE.encode('latin-1'))
    return loader.get_source(loader.name).endswith(SOURCE_LINE)


def get_source_follows_a_bom_and_a_utf8_cookie():
    loader = _loader('zz_sld_bom_utf8', codecs.BOM_UTF8 + _cookie('utf-8')
                     + SOURCE_LINE.encode('utf-8'))
    return loader.get_source(loader.name) == '# coding=utf-8\n' + SOURCE_LINE


def a_bom_with_a_latin1_cookie_is_a_syntax_error():
    loader = _loader('zz_sld_conflict', codecs.BOM_UTF8 + _cookie('latin-1')
                     + SOURCE_LINE.encode('latin-1'))
    try:
        loader.get_source(loader.name)
    except SyntaxError:
        return True
    return False


def get_source_makes_newlines_universal():
    loader = _loader('zz_sld_newlines', b'a = 42\r\nb = -13\rc = 7\n')
    return loader.get_source(loader.name) == 'a = 42\nb = -13\nc = 7\n'


def get_source_of_a_missing_file_raises_import_error():
    loader = importlib.machinery.SourceFileLoader(
        'zz_sld_missing', os.path.join(ROOT, 'zz_sld_missing.py'))
    try:
        loader.get_source(loader.name)
    except ImportError as e:
        return (e.name == 'zz_sld_missing'
                and isinstance(e.__cause__, FileNotFoundError))
    return False


def exec_module_runs_a_latin1_module():
    loader = _loader('zz_sld_exec_latin1',
                     _cookie('latin-1') + SOURCE_LINE.encode('latin-1'))
    return getattr(_exec(loader), '\u00fc') == '\u00c9'


def exec_module_runs_a_koi8_r_module():
    loader = _loader('zz_sld_exec_koi8',
                     "# coding=koi8-r\na = '\u0416'\n".encode('koi8-r'))
    return _exec(loader).a == '\u0416'


def exec_module_runs_a_module_with_a_bom():
    loader = _loader('zz_sld_exec_bom',
                     codecs.BOM_UTF8 + SOURCE_LINE.encode('utf-8'))
    return getattr(_exec(loader), '\u00fc') == '\u00c9'


def exec_module_runs_a_module_with_cr_newlines():
    loader = _loader('zz_sld_exec_cr', b'a = 42\rb = a + 1\r')
    return _exec(loader).b == 43


def load_module_warns_and_registers_the_module():
    name = 'zz_sld_load'
    loader = _loader(name, b'WHERE = "loaded"\n')
    try:
        with warnings.catch_warnings(record=True) as caught:
            warnings.simplefilter('always')
            module = loader.load_module(name)
        return (module.WHERE == 'loaded'
                and sys.modules.get(name) is module
                and module.__loader__ is loader
                and [w.category for w in caught] == [DeprecationWarning])
    finally:
        sys.modules.pop(name, None)


def load_module_re_executes_the_module_already_loaded():
    name = 'zz_sld_reload'
    loader = _loader(name, b'WHERE = "first"\n')
    try:
        with warnings.catch_warnings():
            warnings.simplefilter('ignore', DeprecationWarning)
            first = loader.load_module(name)
            _loader(name, b'WHERE = "second"\n')
            second = loader.load_module(name)
        return second is first and first.WHERE == 'second'
    finally:
        sys.modules.pop(name, None)


def load_module_with_no_name_loads_the_loaders_module():
    name = 'zz_sld_noname'
    loader = _loader(name, b'WHERE = "noname"\n')
    try:
        with warnings.catch_warnings():
            warnings.simplefilter('ignore', DeprecationWarning)
            module = loader.load_module(None)
        return module.__name__ == name and sys.modules.get(name) is module
    finally:
        sys.modules.pop(name, None)


def load_module_of_another_name_raises_import_error():
    loader = _loader('zz_sld_mine', b'')
    try:
        with warnings.catch_warnings():
            warnings.simplefilter('ignore', DeprecationWarning)
            loader.load_module('zz_sld_other')
    except ImportError as e:
        return e.name == 'zz_sld_other' and 'zz_sld_other' not in sys.modules
    return False



def _imported(name, data):
    """The module ``name`` imported by the import system from a file holding
    ``data``: its loader is the one the import gives it, a SourceFileLoader
    in both (#3041)."""
    with open(os.path.join(ROOT, name + '.py'), 'wb') as f:
        f.write(data)
    # The FileFinder for ROOT caches its listing until ROOT's mtime changes,
    # and Linux takes that mtime from a clock that moves once per tick, so a
    # file written in the same tick as the last import from ROOT is not seen.
    importlib.invalidate_caches()
    sys.path.insert(0, ROOT)
    try:
        return importlib.import_module(name)
    finally:
        sys.path.remove(ROOT)


def _imported_source(name, data):
    try:
        return _imported(name, data).__loader__.get_source(name)
    finally:
        sys.modules.pop(name, None)


def an_imported_modules_loader_drops_a_bom():
    return _imported_source('zz_sld_imp_bom',
                            codecs.BOM_UTF8 + SOURCE_LINE.encode('utf-8')) == SOURCE_LINE


def an_imported_modules_loader_follows_a_cookie():
    return (_imported_source('zz_sld_imp_latin1',
                             _cookie('latin-1') + SOURCE_LINE.encode('latin-1'))
            == '# coding=latin-1\n' + SOURCE_LINE)


def an_imported_modules_loader_makes_newlines_universal():
    return (_imported_source('zz_sld_imp_crlf', b'a = 42\r\nb = -13\rc = 7\n')
            == 'a = 42\nb = -13\nc = 7\n')


def an_imported_modules_code_from_a_bom_file_runs():
    name = 'zz_sld_imp_code'
    try:
        module = _imported(name, codecs.BOM_UTF8 + SOURCE_LINE.encode('utf-8'))
        namespace = {}
        exec(module.__loader__.get_code(name), namespace)
        return namespace['\u00fc'] == '\u00c9'
    finally:
        sys.modules.pop(name, None)


def an_imported_modules_loader_repr_is_objects():
    """CPython's repr: ``<_frozen_importlib_external.SourceFileLoader object
    at 0x...>``, naming neither the module nor its file.  Grail's named the
    path, and test_namespace_pkgs found 'namespace' in its fixture directory
    when it asked whether a regular package's loader was a namespace one."""
    name = 'zz_sld_imp_repr'
    try:
        r = repr(_imported(name, b'x = 1\n').__loader__)
        return (r.startswith('<') and r.endswith('>')
                and '.SourceFileLoader object at 0x' in r
                and ROOT not in r and name not in r) or r
    finally:
        sys.modules.pop(name, None)


CHECKS = [
    get_source_of_a_utf8_file_is_its_text,
    get_source_drops_a_bom,
    get_source_follows_a_cookie_on_the_first_line,
    get_source_follows_a_cookie_on_the_second_line,
    get_source_follows_a_bom_and_a_utf8_cookie,
    a_bom_with_a_latin1_cookie_is_a_syntax_error,
    get_source_makes_newlines_universal,
    get_source_of_a_missing_file_raises_import_error,
    exec_module_runs_a_latin1_module,
    exec_module_runs_a_koi8_r_module,
    exec_module_runs_a_module_with_a_bom,
    exec_module_runs_a_module_with_cr_newlines,
    load_module_warns_and_registers_the_module,
    load_module_re_executes_the_module_already_loaded,
    load_module_with_no_name_loads_the_loaders_module,
    load_module_of_another_name_raises_import_error,
    an_imported_modules_loader_drops_a_bom,
    an_imported_modules_loader_follows_a_cookie,
    an_imported_modules_loader_makes_newlines_universal,
    an_imported_modules_code_from_a_bom_file_runs,
    an_imported_modules_loader_repr_is_objects,
]


def outcome(fn):
    try:
        got = fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)
    return True if got is True else 'answered %r' % (got,)


# Filled as the module is imported; CPythonFixtureTestCase reads it.
RESULTS = {}
try:
    for _fn in CHECKS:
        RESULTS[_fn.__name__] = outcome(_fn)
finally:
    shutil.rmtree(ROOT, ignore_errors=True)


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for _name, _got in RESULTS.items():
        if _got is True:
            print('OK  ', _name)
        else:
            print('FAIL', _name, _got)
