"""importlib._bootstrap exists, and _bootstrap_external has the names callers read.

CPython's ``importlib._bootstrap`` and ``importlib._bootstrap_external`` are
its import system; tests and tools also call into them by name.  Grail had no
``importlib._bootstrap`` at all, and its ``_bootstrap_external`` had two
helpers, so ``importlib._bootstrap._load(spec)`` (pydoc's importfile,
test_importlib's test_spec), ``_find_spec`` (test_meta_path) and
``from importlib._bootstrap_external import NamespaceLoader`` (test_unittest's
test_discovery) raised.

Also checked here: ``importlib.util.spec_from_file_location`` makes its
location absolute as CPython does, and with none given uses the loader's
``get_filename`` or ``'<unknown>'``, and with no loader answers None for a
location that is not a source file; and ``machinery.SourceFileLoader`` can
execute the module it names.

Paths are shown relative to the directory the files were written to, as
ROOT.  An exception is recorded as its type and message.  Every expectation
was measured against CPython 3.14 with ``--emit``, and is the same whether
the file runs as ``__main__`` or is imported.
"""

import importlib
import importlib.machinery
import importlib.util
import os
import sys
import tempfile
import warnings

RESULTS = {}

ROOT = os.path.realpath(tempfile.mkdtemp())


def place(rel):
    return os.path.join(ROOT, *rel.split('/'))


def write(rel, text=''):
    path = place(rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)
    return path


write('ibn_found.py', 'X = 1\n')
write('ibn_source.py', 'X = 41\n\ndef f():\n    return X + 1\n')


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, str(e).replace(ROOT, 'ROOT'))


def shown(text):
    return None if text is None else text.replace(ROOT, 'ROOT')


class EggsLoader:
    """A loader that sets ``eggs`` when it executes a module."""

    def create_module(self, spec):
        return None

    def exec_module(self, module):
        module.eggs = 1


class FailingLoader(EggsLoader):

    def exec_module(self, module):
        raise RuntimeError('no eggs')


def the_modules():
    import importlib._bootstrap
    import importlib._bootstrap_external
    return (importlib._bootstrap.__name__,
            importlib._bootstrap_external.__name__,
            importlib._bootstrap is sys.modules['importlib._bootstrap'])


def load():
    spec = importlib.machinery.ModuleSpec('ibn_load', EggsLoader())
    try:
        module = importlib._bootstrap._load(spec)
        return (module.eggs, sys.modules['ibn_load'] is module,
                module.__spec__ is spec, module.__loader__ is spec.loader)
    finally:
        sys.modules.pop('ibn_load', None)


def load_that_fails():
    spec = importlib.machinery.ModuleSpec('ibn_fails', FailingLoader())
    try:
        importlib._bootstrap._load(spec)
    except RuntimeError as e:
        return ('RuntimeError', str(e), 'ibn_fails' in sys.modules)
    return 'no error'


def exec_again():
    spec = importlib.machinery.ModuleSpec('ibn_exec', EggsLoader())
    try:
        module = importlib._bootstrap._load(spec)
        module.eggs = 2
        module.__name__ = 'ham'
        del module.__loader__
        again = importlib._bootstrap._exec(spec, module)
        return (again is module, module.eggs, module.__name__,
                module.__loader__ is spec.loader, hasattr(module, '__file__'))
    finally:
        sys.modules.pop('ibn_exec', None)


def exec_not_in_sys_modules():
    import types
    spec = importlib.machinery.ModuleSpec('ibn_absent', EggsLoader())
    importlib._bootstrap._exec(spec, types.ModuleType('ibn_absent'))


def find_spec_with_no_meta_path():
    saved = sys.meta_path[:]
    with warnings.catch_warnings(record=True) as caught:
        warnings.simplefilter('always')
        sys.meta_path[:] = []
        try:
            spec = importlib._bootstrap._find_spec('ibn_nothing_here', None)
        finally:
            sys.meta_path[:] = saved
    return (spec, [w.category.__name__ for w in caught])


def find_spec_on_a_path():
    spec = importlib._bootstrap._find_spec('ibn_found', [ROOT])
    return (spec.name, shown(spec.origin), 'ibn_found' in sys.modules)


def the_external_names():
    from importlib._bootstrap_external import NamespaceLoader
    ext = importlib._bootstrap_external
    loaders = ext._get_supported_file_loaders()
    return (NamespaceLoader is importlib.machinery.NamespaceLoader,
            ext.SourceFileLoader is importlib.machinery.SourceFileLoader,
            (importlib.machinery.SourceFileLoader,
             importlib.machinery.SOURCE_SUFFIXES) in loaders,
            seen_in_os_environ(ext._os))


def seen_in_os_environ(module):
    # test_case_sensitivity's question: does a change to os.environ show in
    # _os.environ?  CPython's _os is posix, whose environ has bytes keys.
    os.environ['IBN_CASE'] = '1'
    try:
        return 'IBN_CASE' in module.environ or b'IBN_CASE' in module.environ
    finally:
        del os.environ['IBN_CASE']


def fix_up_a_namespace():
    cwd = os.getcwd()
    os.chdir(ROOT)
    try:
        ns = {}
        importlib._bootstrap_external._fix_up_module(ns, 'hello', 'hello.py')
        spec = ns['__spec__']
        return (ns['__file__'], ns['__cached__'], spec.name, shown(spec.origin),
                type(ns['__loader__']).__name__, spec.loader is ns['__loader__'])
    finally:
        os.chdir(cwd)


def file_locations():
    cwd = os.getcwd()
    os.chdir(ROOT)
    try:
        util = importlib.util
        relative = util.spec_from_file_location('a', 'a.py')

        class Named:
            def get_filename(self, name):
                return '/somewhere/' + name + '.py'

        named = util.spec_from_file_location('b', loader=Named())
        unknown = util.spec_from_file_location('c', loader=object())
        package = util.spec_from_file_location(
            'p', '/x/p/__init__.py', submodule_search_locations=[])
        return (shown(relative.origin), named.origin, unknown.origin,
                package.submodule_search_locations,
                util.spec_from_file_location('d'),
                util.spec_from_file_location('e', 'e.eggs'))
    finally:
        os.chdir(cwd)


def source_file_loader_executes():
    path = place('ibn_source.py')
    loader = importlib.machinery.SourceFileLoader('ibn_source', path)
    spec = importlib.util.spec_from_file_location('ibn_source', path,
                                                  loader=loader)
    try:
        module = importlib._bootstrap._load(spec)
        return (module.X, module.f(), shown(module.__file__),
                sys.modules['ibn_source'] is module)
    finally:
        sys.modules.pop('ibn_source', None)


ACTUAL = {
    'the two modules': outcome(the_modules),
    '_load': outcome(load),
    '_load of a module that fails': outcome(load_that_fails),
    '_exec into the same module': outcome(exec_again),
    '_exec of a module not in sys.modules': outcome(exec_not_in_sys_modules),
    '_find_spec with an empty meta path': outcome(find_spec_with_no_meta_path),
    '_find_spec in a path': outcome(find_spec_on_a_path),
    '_bootstrap_external names': outcome(the_external_names),
    '_fix_up_module': outcome(fix_up_a_namespace),
    'spec_from_file_location locations': outcome(file_locations),
    'SourceFileLoader executes': outcome(source_file_loader_executes),
}

EXPECTED = {'the two modules': ('importlib._bootstrap', 'importlib._bootstrap_external', True),
            '_load': (1, True, True, True),
            '_load of a module that fails': ('RuntimeError', 'no eggs', False),
            '_exec into the same module': (True, 1, 'ibn_exec', True, False),
            '_exec of a module not in sys.modules': "ImportError: module 'ibn_absent' not in sys.modules",
            '_find_spec with an empty meta path': (None, ['ImportWarning']),
            '_find_spec in a path': ('ibn_found', 'ROOT/ibn_found.py', False),
            '_bootstrap_external names': (True, True, True, True),
            '_fix_up_module': ('hello.py', None, 'hello', 'ROOT/hello.py', 'SourceFileLoader', True),
            'spec_from_file_location locations': ('ROOT/a.py',
                                                  '/somewhere/b.py',
                                                  '<unknown>',
                                                  ['/x/p'],
                                                  None,
                                                  None),
            'SourceFileLoader executes': (41, 42, 'ROOT/ibn_source.py', True)}


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


for _name, _got in ACTUAL.items():
    _want = EXPECTED.get(_name, '<no expectation>')
    RESULTS[_name] = (_got == _want) or ('got: ' + repr(_got)[:200] + ' want: ' + repr(_want)[:200])


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        pprint.pprint(ACTUAL, width=100, sort_dicts=False)
    else:
        for name, got in RESULTS.items():
            if got is True:
                print('OK', name)
            else:
                print('FAIL', name, got)
