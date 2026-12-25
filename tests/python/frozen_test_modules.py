"""FrozenImporter finds and loads CPython's frozen test modules.

CPython freezes a family of test modules into the interpreter (__hello__,
__phello__ and their aliases, Python/frozen.c) for test_importlib's frozen
tests.  Grail freezes nothing, and its _imp answered None for every name, so
FrozenImporter found none of them and every one of those tests errored.  _imp
now answers for them as CPython 3.14 does, compiling each from the source
CPython froze it from, and sys._stdlib_dir names the directory that source is
in.

Frozen modules are turned on explicitly here: an installed CPython uses them by
default, a Grail session (like a CPython run from its build tree) does not.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import contextlib
import io
import os
import sys
import types

import _imp
import importlib.machinery

FrozenImporter = importlib.machinery.FrozenImporter

_NAMES = [
    '__hello__', '__hello_alias__', '__phello_alias__',
    '__phello_alias__.spam', '__phello__', '__phello__.__init__',
    '__phello__.ham', '__phello__.ham.__init__', '__phello__.ham.eggs',
    '__phello__.spam', '__hello_only__',
]


@contextlib.contextmanager
def _frozen(enabled=True):
    _imp._override_frozen_modules_for_tests(1 if enabled else -1)
    try:
        yield
    finally:
        _imp._override_frozen_modules_for_tests(0)


def the_test_family_is_frozen():
    with _frozen():
        return [[name, list(_imp.find_frozen(name)[1:]), _imp.is_frozen(name)]
                for name in _NAMES]


def the_bootstrap_names_are_frozen():
    with _frozen():
        return [[name, list(_imp.find_frozen(name)[1:])]
                for name in ('_frozen_importlib', '_frozen_importlib_external',
                             'zipimport')]


def a_module_spec():
    with _frozen():
        spec = FrozenImporter.find_spec('__hello__')
    return [spec.name, spec.loader is FrozenImporter, spec.origin,
            spec.has_location, spec.submodule_search_locations,
            spec.loader_state.origname,
            spec.loader_state.filename
            == os.path.join(sys._stdlib_dir, '__hello__.py')]


def a_package_spec():
    with _frozen():
        spec = FrozenImporter.find_spec('__phello__')
    return [spec.submodule_search_locations
            == [os.path.join(sys._stdlib_dir, '__phello__')],
            spec.loader_state.filename
            == os.path.join(sys._stdlib_dir, '__phello__', '__init__.py')]


def exec_module_runs_the_code():
    with _frozen():
        spec = FrozenImporter.find_spec('__hello__')
        module = types.ModuleType('__hello__')
        module.__spec__ = spec
        FrozenImporter.exec_module(module)
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        module.main()
    return [module.initialized, out.getvalue(), repr(module),
            module.TestFrozenUtf8_2.__doc__]


def code_is_named_for_the_frozen_module():
    with _frozen():
        return [FrozenImporter.get_code(name).co_filename
                for name in ('__hello__', '__hello_alias__', '__phello__.spam',
                             '__hello_only__')]


def frozen_only_runs_its_own_two_lines():
    with _frozen():
        code = _imp.get_frozen_object('__hello_only__')
    ns = {}
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        exec(code, ns)
    return [ns['initialized'], out.getvalue()]


def is_package_and_source():
    with _frozen():
        return [FrozenImporter.is_package('__phello__'),
                FrozenImporter.is_package('__phello__.spam'),
                FrozenImporter.get_source('__hello__')]


def turned_off_only_the_bootstrap_is_frozen():
    with _frozen(False):
        out = [FrozenImporter.find_spec('__hello__'),
               FrozenImporter.find_spec('__hello_only__'),
               _imp.is_frozen('__hello__'),
               _imp.is_frozen('_frozen_importlib')]
        try:
            _imp.get_frozen_object('__hello__')
        except ImportError as e:
            out.append([str(e), e.name])
    return out


def not_frozen_raises_with_the_name():
    out = []
    with _frozen():
        for meth in ('get_code', 'get_source', 'is_package'):
            try:
                getattr(FrozenImporter, meth)('importlib')
            except ImportError as e:
                out.append(e.name)
        out.append(_imp.find_frozen('importlib'))
    return out


def stdlib_dir_holds_the_stdlib():
    import textwrap
    return os.path.dirname(textwrap.__file__) == sys._stdlib_dir


def _results():
    out = {}
    checks = [
        the_test_family_is_frozen,
        the_bootstrap_names_are_frozen,
        a_module_spec,
        a_package_spec,
        exec_module_runs_the_code,
        code_is_named_for_the_frozen_module,
        frozen_only_runs_its_own_two_lines,
        is_package_and_source,
        turned_off_only_the_bootstrap_is_frozen,
        not_frozen_raises_with_the_name,
        stdlib_dir_holds_the_stdlib,
    ]
    for check in checks:
        try:
            out[check.__name__] = check()
        except Exception as e:
            out[check.__name__] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'the_test_family_is_frozen': [['__hello__', [False, '__hello__'], True], ['__hello_alias__', [False, '__hello__'], True], ['__phello_alias__', [True, '__hello__'], True], ['__phello_alias__.spam', [False, '__hello__'], True], ['__phello__', [True, '__phello__'], True], ['__phello__.__init__', [False, '<__phello__'], True], ['__phello__.ham', [True, '__phello__.ham'], True], ['__phello__.ham.__init__', [False, '<__phello__.ham'], True], ['__phello__.ham.eggs', [False, '__phello__.ham.eggs'], True], ['__phello__.spam', [False, '__phello__.spam'], True], ['__hello_only__', [False, None], True]],
    'the_bootstrap_names_are_frozen': [['_frozen_importlib', [False, 'importlib._bootstrap']], ['_frozen_importlib_external', [False, 'importlib._bootstrap_external']], ['zipimport', [False, 'zipimport']]],
    'a_module_spec': ['__hello__', True, 'frozen', False, None, '__hello__', True],
    'a_package_spec': [True, True],
    'exec_module_runs_the_code': [True, 'Hello world!\n', "<module '__hello__' (frozen)>", 'π'],
    'code_is_named_for_the_frozen_module': ['<frozen __hello__>', '<frozen __hello__>', '<frozen __phello__.spam>', '<frozen frozen_only>'],
    'frozen_only_runs_its_own_two_lines': [True, 'Hello world!\n'],
    'is_package_and_source': [True, False, None],
    'turned_off_only_the_bootstrap_is_frozen': [None, None, False, True, ["No such frozen object named '__hello__'", '__hello__']],
    'not_frozen_raises_with_the_name': ['importlib', 'importlib', 'importlib', None],
    'stdlib_dir_holds_the_stdlib': True,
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
