"""importlib.util.LazyLoader defers a module's execution to its first attribute
access.

Grail had no LazyLoader.  It now has CPython 3.14.8's, unchanged.  Once
loaded, a lazy module's class is set back to the one it had, from inside
_LazyModule.__getattribute__, where the module is ``self`` in a running
method; Grail makes that change from a forked process (#2878).  A module
that sets its own class while it loads keeps that class.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib
import importlib.abc
import importlib.util as util
import sys
import threading
import time
import types


class Importer(importlib.abc.MetaPathFinder, importlib.abc.Loader):
    """A finder and loader of one module from source text, made lazy."""

    def __init__(self, name, source, delay=0.0):
        self.name = name
        self.source = source
        self.delay = delay
        self.loads = 0

    def find_spec(self, name, path, target=None):
        if name != self.name:
            return None
        return util.spec_from_loader(name, util.LazyLoader(self))

    def exec_module(self, module):
        time.sleep(self.delay)
        self.loads += 1
        exec(self.source, module.__dict__)


def _lazy(source, name='grail_lazy_fixture', delay=0.0):
    """A module made lazy by hand, as test_lazy's new_module makes one."""
    importer = Importer(name, source, delay)
    spec = util.spec_from_loader(name, util.LazyLoader(importer))
    module = spec.loader.create_module(spec)
    if module is None:
        module = types.ModuleType(name)
    module.__spec__ = spec
    module.__loader__ = spec.loader
    spec.loader.exec_module(module)
    return importer, module


def _outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def check_defers_until_read():
    importer, module = _lazy('x = 1\ny = x + 1\n')
    before = (importer.loads, type(module) is util._LazyModule)
    value = module.y
    return [before, value, importer.loads, module.x, importer.loads]


def check_import_through_meta_path():
    name = 'grail_lazy_meta'
    importer = Importer(name, 'answer = 42\n')
    sys.meta_path.insert(0, importer)
    try:
        module = importlib.import_module(name)
        before = importer.loads
        answer = module.answer
        return [before, answer, importer.loads, sys.modules[name] is module,
                module.__loader__ is importer, module.__spec__.loader is importer]
    finally:
        sys.meta_path.remove(importer)
        sys.modules.pop(name, None)


def check_from_import():
    name = 'grail_lazy_from'
    importer = Importer(name, 'value = "loaded"\n')
    sys.meta_path.insert(0, importer)
    try:
        ns = {}
        exec('from %s import value' % name, ns)
        return [ns['value'], importer.loads]
    finally:
        sys.meta_path.remove(importer)
        sys.modules.pop(name, None)


def check_attributes_set_before_load():
    importer, module = _lazy('attr = 42\nkept = "module"\n__name__ = "changed"\n')
    module.kept = 'caller'
    module.extra = 'new'
    return [module.attr, module.kept, module.extra, module.__name__,
            importer.loads]


def check_name_set_by_module():
    importer, module = _lazy('__name__ = "changed"\n')
    return module.__name__


def check_store_and_delete_after_load():
    importer, module = _lazy('attr = 1\n')
    module.attr = 6
    stored = module.attr
    del module.attr
    gone = hasattr(module, 'attr')
    module.later = 'x'
    return [stored, gone, module.later, importer.loads]


def check_delete_triggers_load():
    importer, module = _lazy('attr = 1\n')
    del module.attr
    return [importer.loads, hasattr(module, 'attr'),
            _outcome(lambda: delattr(module, 'missing'))]


def check_delete_preexisting():
    importer, module = _lazy('pass\n')
    del module.__name__
    return [importer.loads, hasattr(module, '__name__')]


def check_missing_attribute():
    importer, module = _lazy('present = 1\n')
    return [_outcome(lambda: module.absent), importer.loads,
            getattr(module, 'absent', 'default')]


def check_module_getattr():
    importer, module = _lazy(
        'def __getattr__(name):\n'
        '    return "dynamic " + name\n')
    return [module.anything, importer.loads]


def check_load_error():
    importer, module = _lazy('raise RuntimeError("boom")\n')
    first = _outcome(lambda: module.x)
    return [first, importer.loads]


def check_substituted_in_sys_modules():
    name = 'grail_lazy_subst'
    sys.modules[name] = types.ModuleType(name)
    try:
        importer, module = _lazy('x = 1\n', name=name)
        return _outcome(lambda: module.x)
    finally:
        sys.modules.pop(name, None)


def check_one_load_from_two_threads():
    importer, module = _lazy('attr = 7\n', delay=0.05)
    results, errors = [], []

    def read():
        try:
            results.append(module.attr)
        except Exception as e:
            errors.append('%s: %s' % (type(e).__name__, e))

    threads = [threading.Thread(target=read) for _ in range(3)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    return [sorted(results), errors, importer.loads]


def check_reentrant_read_during_load():
    # The module reads itself while it loads, as a package's submodule reads
    # its parent: the read is answered, not loaded again.  (It reads a name
    # the module had before: one this exec binds is in the module's dict only
    # once the exec returns, in Grail.)
    name = 'grail_lazy_reentrant'
    importer, module = _lazy(
        'import sys\n'
        'seen = sys.modules[__name__].__name__\n', name=name)
    sys.modules[name] = module
    try:
        return [module.seen, importer.loads]
    finally:
        sys.modules.pop(name, None)


def check_factory():
    class Collect:
        def __init__(self, *args, **kwargs):
            self.args = args
            self.kwargs = kwargs

        def exec_module(self, module):
            pass

    factory = util.LazyLoader.factory(Collect)
    lazy = factory('name', 'path', kw='kw')
    return [type(lazy).__name__, lazy.loader.args, lazy.loader.kwargs]


def check_needs_exec_module():
    return [_outcome(lambda: util.LazyLoader(object)),
            _outcome(lambda: util.LazyLoader.factory(object))]


def check_create_module_delegates():
    class Creating(importlib.abc.Loader):
        def create_module(self, spec):
            m = types.ModuleType(spec.name)
            m.made = True
            return m

        def exec_module(self, module):
            pass

    spec = util.spec_from_loader('grail_lazy_create', util.LazyLoader(Creating()))
    return getattr(spec.loader.create_module(spec), 'made', None)


def check_util_all():
    return [sorted(util.__all__),
            all(hasattr(util, n) for n in util.__all__),
            issubclass(util.LazyLoader, importlib.abc.Loader)]


def check_class_after_load():
    importer, module = _lazy('x = 1\n')
    before = type(module).__name__
    module.x
    after = type(module)
    return [before, after.__name__, after is types.ModuleType, importer.loads,
            module.x, importer.loads]


def check_class_after_a_delete_loads():
    importer, module = _lazy('x = 1\n')
    del module.x
    return [type(module) is types.ModuleType, hasattr(module, 'x'),
            importer.loads]


_SETS_ITS_OWN_CLASS = """\
import sys
from types import ModuleType

CONSTANT = 3.14

class ImmutableModule(ModuleType):
    def __setattr__(self, name, value):
        raise AttributeError('Read-only attribute!')

    def __delattr__(self, name):
        raise AttributeError('Read-only attribute!')

sys.modules[__name__].__class__ = ImmutableModule
"""


def check_module_that_sets_its_own_class():
    name = 'grail_lazy_immutable'
    importer, module = _lazy(_SETS_ITS_OWN_CLASS, name)
    sys.modules[name] = module
    try:
        value = module.CONSTANT
        kind = type(module).__name__
        store = _outcome(lambda: setattr(module, 'CONSTANT', 2.71))
        delete = _outcome(lambda: delattr(module, 'CONSTANT'))
        return [value, kind, store, delete, module.CONSTANT, importer.loads]
    finally:
        del sys.modules[name]


def _results():
    checks = {
        'defers_until_read': check_defers_until_read,
        'import_through_meta_path': check_import_through_meta_path,
        'from_import': check_from_import,
        'attributes_set_before_load': check_attributes_set_before_load,
        'name_set_by_module': check_name_set_by_module,
        'store_and_delete_after_load': check_store_and_delete_after_load,
        'delete_triggers_load': check_delete_triggers_load,
        'delete_preexisting': check_delete_preexisting,
        'missing_attribute': check_missing_attribute,
        'module_getattr': check_module_getattr,
        'load_error': check_load_error,
        'substituted_in_sys_modules': check_substituted_in_sys_modules,
        'one_load_from_two_threads': check_one_load_from_two_threads,
        'reentrant_read_during_load': check_reentrant_read_during_load,
        'factory': check_factory,
        'needs_exec_module': check_needs_exec_module,
        'create_module_delegates': check_create_module_delegates,
        'util_all': check_util_all,
        'class_after_load': check_class_after_load,
        'class_after_a_delete_loads': check_class_after_a_delete_loads,
        'module_that_sets_its_own_class': check_module_that_sets_its_own_class,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'defers_until_read': [(0, True), 2, 1, 1, 1],
    'import_through_meta_path': [0, 42, 1, True, True, True],
    'from_import': ['loaded', 1],
    'attributes_set_before_load': [42, 'caller', 'new', 'changed', 1],
    'name_set_by_module': 'changed',
    'store_and_delete_after_load': [6, False, 'x', 1],
    'delete_triggers_load': [1, False, "AttributeError: 'module' object has no attribute 'missing'"],
    'delete_preexisting': [1, False],
    'missing_attribute': ["AttributeError: module 'grail_lazy_fixture' has no attribute 'absent'", 1, 'default'],
    'module_getattr': ['dynamic anything', 1],
    'load_error': ['RuntimeError: boom', 1],
    'substituted_in_sys_modules': "ValueError: module object for 'grail_lazy_subst' substituted in sys.modules during a lazy load",
    'one_load_from_two_threads': [[7, 7, 7], [], 1],
    'reentrant_read_during_load': ['grail_lazy_reentrant', 1],
    'factory': ['LazyLoader', ('name', 'path'), {'kw': 'kw'}],
    'needs_exec_module': ['TypeError: loader must define exec_module()', 'TypeError: loader must define exec_module()'],
    'create_module_delegates': True,
    'util_all': [['LazyLoader', 'Loader', 'MAGIC_NUMBER', 'cache_from_source', 'decode_source', 'find_spec', 'module_from_spec', 'resolve_name', 'source_from_cache', 'source_hash', 'spec_from_file_location', 'spec_from_loader'], True, True],
    'class_after_load': ['_LazyModule', 'module', True, 1, 1, 1],
    'class_after_a_delete_loads': [True, False, 1],
    'module_that_sets_its_own_class': [3.14, 'ImmutableModule', 'AttributeError: Read-only attribute!', 'AttributeError: Read-only attribute!', 3.14, 1],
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
