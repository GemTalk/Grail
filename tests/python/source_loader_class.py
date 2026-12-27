"""The loader the import gives a source module is an
importlib.machinery.SourceFileLoader, as CPython's is (#3041).

Grail's import gave every module loaded from a .py file a loader of its own
Smalltalk class, PySourceFileLoader, while importlib.machinery.SourceFileLoader
was a separate Python class.  So the loader was no instance of it, and a
loader built for the same file was not equal to it, because FileLoader.__eq__
compares the two loaders' classes: pydoc.importfile(path).__spec__ differed
from the spec the import gave the same module (test_pydoc test_importfile).
importlib.machinery.SourceFileLoader is now the import's own class.

The rows build a module and a package in a fresh directory, import them, and
compare their loaders, and the loaders' attributes, with loaders built
directly, by spec_from_file_location, by pydoc.importfile and by a FileFinder,
and with subclasses that override get_data or __init__.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
SourceLoaderClassTestCase asserts is empty.
"""

import importlib
import importlib.abc
import importlib.machinery as machinery
import importlib.util
import os
import pydoc
import sys
import tempfile
import types
import warnings

r = {}

SourceFileLoader = machinery.SourceFileLoader
MOD = 'grail_srcldr_probe'
PKG = 'grail_srcldr_pkg'


def outcome(thunk):
    # The answer, or the exception by class and message.
    try:
        return thunk()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def base(path):
    return os.path.basename(path)


def class_in_repr(obj):
    # The class name in a default repr, without its module, which is
    # _frozen_importlib_external in CPython and importlib.machinery here.
    return repr(obj).split(' object at 0x')[0].rsplit('.', 1)[-1]


_dir = tempfile.mkdtemp()
with open(os.path.join(_dir, MOD + '.py'), 'w') as f:
    f.write('VALUE = 42\n')
os.mkdir(os.path.join(_dir, PKG))
with open(os.path.join(_dir, PKG, '__init__.py'), 'w') as f:
    f.write('PKG = True\n')

sys.path.insert(0, _dir)
try:
    probe = importlib.import_module(MOD)
    pkg = importlib.import_module(PKG)
finally:
    sys.path.remove(_dir)

loader = probe.__loader__
direct = SourceFileLoader(MOD, probe.__file__)


class GetDataLoader(SourceFileLoader):
    def get_data(self, path):
        return b'VALUE = "from get_data"\n'


class InitLoader(SourceFileLoader):
    def __init__(self, fullname, path, extra):
        super().__init__(fullname, path)
        self.extra = extra


def run_exec_module(a_loader):
    module = types.ModuleType(MOD)
    a_loader.exec_module(module)
    return module.VALUE


def run_load_module():
    saved = sys.modules.pop(MOD)
    try:
        with warnings.catch_warnings():
            warnings.simplefilter('ignore', DeprecationWarning)
            module = direct.load_module(MOD)
        return [module.VALUE, sys.modules.get(MOD) is module]
    finally:
        sys.modules[MOD] = saved


def run_importfile():
    try:
        return pydoc.importfile(probe.__file__).__spec__ == probe.__spec__
    finally:
        sys.modules[MOD] = probe


r['an imported module has a SourceFileLoader'] = [
    type(loader) is SourceFileLoader, isinstance(loader, SourceFileLoader),
    probe.__spec__.loader is loader]
r['so does a package, and a stdlib package'] = [
    type(pkg.__loader__) is SourceFileLoader,
    isinstance(sys.modules['email'].__loader__ if 'email' in sys.modules
               else importlib.import_module('email').__loader__,
               SourceFileLoader)]
r['the class is importlib.machinery.SourceFileLoader'] = [
    SourceFileLoader.__name__, SourceFileLoader.__qualname__,
    type(loader).__name__,
    SourceFileLoader is importlib._bootstrap_external.SourceFileLoader]
r['name and path'] = [loader.name, base(loader.path), pkg.__loader__.name,
                      base(pkg.__loader__.path)]
r['a loader built for the same file is equal and hashes alike'] = [
    direct == loader, loader == direct, direct != loader,
    hash(direct) == hash(loader)]
r['a loader for another name or file, or no loader, is not equal'] = [
    SourceFileLoader('other', probe.__file__) == loader,
    SourceFileLoader(MOD, probe.__file__ + 'x') == loader,
    loader == 42, loader == None]
r["spec_from_file_location's spec equals the import's"] = (
    importlib.util.spec_from_file_location(MOD, probe.__file__)
    == probe.__spec__)
r["pydoc.importfile's spec equals the import's"] = outcome(run_importfile)
r["a FileFinder's loader equals the import's"] = outcome(lambda: (
    lambda spec: [type(spec.loader) is SourceFileLoader,
                  spec.loader == SourceFileLoader(MOD, spec.origin)])(
        machinery.FileFinder(_dir, (SourceFileLoader,
                                    machinery.SOURCE_SUFFIXES)
                             ).find_spec(MOD)))
r['keyword arguments'] = outcome(lambda: (
    lambda L: [L.name, L.path])(SourceFileLoader(fullname='m', path='/x/m.py')))
r['a missing argument'] = outcome(lambda: SourceFileLoader('m'))
r['too many arguments'] = outcome(lambda: SourceFileLoader('m', 'p', 'q'))
r['an unknown keyword'] = outcome(lambda: SourceFileLoader('m', 'p', x=1))
r['get_filename with and without the name'] = [
    base(direct.get_filename()), base(direct.get_filename(MOD)),
    outcome(lambda: direct.get_filename('other'))]
r['get_data, get_source and is_package'] = [
    direct.get_data(probe.__file__), direct.get_source(MOD),
    loader.is_package(MOD), pkg.__loader__.is_package(PKG)]
r['exec_module runs the source in a module'] = outcome(
    lambda: run_exec_module(direct))
r['load_module answers the module it put in sys.modules'] = outcome(
    run_load_module)
r['create_module answers None'] = direct.create_module(probe.__spec__)
r['a subclass that overrides get_data'] = outcome(lambda: (
    lambda s: [isinstance(s, SourceFileLoader), type(s).__name__,
               s.get_source(MOD), run_exec_module(s),
               s == direct, s == GetDataLoader(MOD, probe.__file__)])(
        GetDataLoader(MOD, probe.__file__)))
r['a subclass with an __init__ of its own'] = outcome(lambda: (
    lambda s: [s.name, s.path, s.extra, sorted(vars(s))])(
        InitLoader('m', '/x/m.py', 3)))
r['vars() of a loader'] = [
    sorted(vars(direct)), vars(direct) == vars(loader), base(vars(loader)['path']),
    hasattr(direct, '__dict__')]
r['the repr names the class'] = [
    class_in_repr(loader), class_in_repr(direct),
    class_in_repr(GetDataLoader(MOD, probe.__file__)),
    ' object at 0x' in repr(loader)]
r['the importlib.abc classes it is registered with'] = [
    isinstance(loader, importlib.abc.FileLoader),
    isinstance(loader, importlib.abc.SourceLoader),
    isinstance(loader, importlib.abc.InspectLoader),
    issubclass(SourceFileLoader, importlib.abc.ExecutionLoader)]

sys.modules.pop(MOD, None)
sys.modules.pop(PKG, None)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    "a FileFinder's loader equals the import's": [True, True],
    'a loader built for the same file is equal and hashes alike': [True, True, False, True],
    'a loader for another name or file, or no loader, is not equal': [False, False, False, False],
    'a missing argument': "TypeError: FileLoader.__init__() missing 1 required positional argument: 'path'",
    'a subclass that overrides get_data': [True, 'GetDataLoader', 'VALUE = "from get_data"\n', 'from get_data', False, True],
    'a subclass with an __init__ of its own': ['m', '/x/m.py', 3, ['extra', 'name', 'path']],
    'an imported module has a SourceFileLoader': [True, True, True],
    'an unknown keyword': "TypeError: FileLoader.__init__() got an unexpected keyword argument 'x'",
    'create_module answers None': None,
    'exec_module runs the source in a module': 42,
    'get_data, get_source and is_package': [b'VALUE = 42\n', 'VALUE = 42\n', False, True],
    'get_filename with and without the name': ['grail_srcldr_probe.py', 'grail_srcldr_probe.py', 'ImportError: loader for grail_srcldr_probe cannot handle other'],
    'keyword arguments': ['m', '/x/m.py'],
    'load_module answers the module it put in sys.modules': [42, True],
    'name and path': ['grail_srcldr_probe', 'grail_srcldr_probe.py', 'grail_srcldr_pkg', '__init__.py'],
    "pydoc.importfile's spec equals the import's": True,
    'so does a package, and a stdlib package': [True, True],
    "spec_from_file_location's spec equals the import's": True,
    'the class is importlib.machinery.SourceFileLoader': ['SourceFileLoader', 'SourceFileLoader', 'SourceFileLoader', True],
    'the importlib.abc classes it is registered with': [True, True, True, True],
    'the repr names the class': ['SourceFileLoader', 'SourceFileLoader', 'GetDataLoader', True],
    'too many arguments': 'TypeError: FileLoader.__init__() takes 3 positional arguments but 4 were given',
    'vars() of a loader': [['name', 'path'], True, 'grail_srcldr_probe.py', True],
}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)
