"""_imp, and importlib.machinery's BuiltinImporter, FrozenImporter,
WindowsRegistryFinder and ExtensionFileLoader.

CPython's importlib._bootstrap defines BuiltinImporter and FrozenImporter over
the C module _imp; _bootstrap_external defines WindowsRegistryFinder and
ExtensionFileLoader; importlib.abc registers all four.  Grail had none of
them, and no _imp, so test_importlib's test_abc and StartupTests failed on the
names.  A built-in module's loader is BuiltinImporter, as ``sys.__loader__``
is in CPython; Grail's was None.

Grail freezes nothing, so these checks use names CPython does not freeze
either.

Each check prints OK when Grail does what CPython 3.14 does; run this file
under CPython to see the expected output.
"""

import _imp
import builtins
import importlib.abc
import importlib.machinery
import importlib.util
import sys
import warnings

M = importlib.machinery
NOT_A_MODULE = 'no_such_module_for_imp_checks'


def _error(fn):
    try:
        fn()
    except Exception as e:
        return e
    return None


def imp_is_builtin_answers_as_cpython():
    return (_imp.is_builtin('sys'), _imp.is_builtin('builtins'),
            _imp.is_builtin(NOT_A_MODULE)) == (-1, -1, 0)


def imp_create_builtin_answers_the_module():
    return _imp.create_builtin(sys.__spec__) is sys


def imp_create_builtin_of_another_name_answers_none():
    spec = importlib.util.spec_from_loader(NOT_A_MODULE, None)
    return _imp.create_builtin(spec) is None


def imp_exec_builtin_and_exec_dynamic_answer_zero():
    return (_imp.exec_builtin(sys), _imp.exec_dynamic(sys)) == (0, 0)


def imp_finds_no_frozen_module_by_an_unfrozen_name():
    return (_imp.find_frozen(NOT_A_MODULE) is None
            and _imp.is_frozen(NOT_A_MODULE) is False)


def imp_get_frozen_object_raises_importerror_naming_it():
    e = _error(lambda: _imp.get_frozen_object(NOT_A_MODULE))
    return (type(e) is ImportError
            and str(e) == f'No such frozen object named {NOT_A_MODULE!r}'
            and e.name == NOT_A_MODULE)


def imp_is_frozen_package_raises_importerror_naming_it():
    e = _error(lambda: _imp.is_frozen_package(NOT_A_MODULE))
    return type(e) is ImportError and e.name == NOT_A_MODULE


def imp_override_frozen_modules_answers_none():
    return (_imp._override_frozen_modules_for_tests(1),
            _imp._override_frozen_modules_for_tests(0)) == (None, None)


def imp_import_lock_is_taken_and_released():
    before = _imp.lock_held()
    _imp.acquire_lock()
    held = _imp.lock_held()
    _imp.release_lock()
    e = _error(_imp.release_lock)
    return (before is False and held is True and _imp.lock_held() is False
            and type(e) is RuntimeError
            and str(e) == 'not holding the import lock')


def imp_magic_number_token_is_util_magic_number():
    token = _imp.pyc_magic_number_token
    return token.to_bytes(4, 'little') == importlib.util.MAGIC_NUMBER


def imp_source_hash_is_util_source_hash():
    return (_imp.source_hash(_imp.pyc_magic_number_token, b'x = 1\n')
            == importlib.util.source_hash(b'x = 1\n'))


def imp_check_hash_based_pycs_is_default():
    return _imp.check_hash_based_pycs == 'default'


def builtin_importer_finds_sys():
    spec = M.BuiltinImporter.find_spec('sys')
    return (spec.name == 'sys' and spec.loader is M.BuiltinImporter
            and spec.origin == 'built-in' and not spec.has_location
            and spec.submodule_search_locations is None)


def builtin_importer_finds_no_module_that_is_not_built_in():
    return (M.BuiltinImporter.find_spec('importlib.machinery') is None
            and M.BuiltinImporter.find_spec(NOT_A_MODULE) is None)


def builtin_importer_refuses_to_create_another_module():
    spec = importlib.util.spec_from_loader(NOT_A_MODULE, None)
    e = _error(lambda: M.BuiltinImporter.create_module(spec))
    return (type(e) is ImportError
            and str(e) == f'{NOT_A_MODULE!r} is not a built-in module'
            and e.name == NOT_A_MODULE)


def builtin_importer_inspects_a_built_in_module():
    B = M.BuiltinImporter
    e = _error(lambda: B.is_package(NOT_A_MODULE))
    return (B.get_code('sys') is None and B.get_source('sys') is None
            and B.is_package('sys') is False
            and type(e) is ImportError
            and str(e) == f'{NOT_A_MODULE!r} is not a built-in module')


def sys_loader_is_builtin_importer():
    return (sys.__loader__ is M.BuiltinImporter
            and sys.__spec__.loader is M.BuiltinImporter)


def builtins_loader_is_builtin_importer():
    return (builtins.__loader__ is M.BuiltinImporter
            and builtins.__spec__.loader is M.BuiltinImporter)


def every_built_in_module_imported_has_a_loader():
    missing = [name for name, module in list(sys.modules.items())
               if M.BuiltinImporter.find_spec(name)
               and getattr(module, '__loader__', None) is None]
    return missing == []


def a_built_in_spec_repr_names_its_loader():
    return (repr(sys.__spec__) == "ModuleSpec(name='sys', loader=%r, "
            "origin='built-in')" % (M.BuiltinImporter,))


def a_built_in_spec_equals_the_one_the_importer_finds():
    return M.BuiltinImporter.find_spec('sys') == sys.__spec__


def a_spec_made_with_no_loader_keeps_none():
    spec = M.ModuleSpec('anything', None, origin='built-in')
    return spec.loader is None


def a_spec_loader_store_stores():
    spec = M.ModuleSpec('anything', None)
    spec.loader = M.BuiltinImporter
    return spec.loader is M.BuiltinImporter


def frozen_importer_finds_no_module_that_is_not_frozen():
    return (M.FrozenImporter.find_spec('json') is None
            and M.FrozenImporter.find_spec(NOT_A_MODULE) is None)


def frozen_importer_refuses_to_inspect_an_unfrozen_module():
    e = _error(lambda: M.FrozenImporter.is_package('json'))
    return type(e) is ImportError and str(e) == "'json' is not a frozen module"


def the_abcs_register_the_finders_and_loaders():
    A = importlib.abc
    return (all(issubclass(cls, A.MetaPathFinder)
                for cls in (M.BuiltinImporter, M.FrozenImporter,
                            M.PathFinder, M.WindowsRegistryFinder))
            and all(issubclass(cls, A.InspectLoader)
                    for cls in (M.BuiltinImporter, M.FrozenImporter,
                                M.ExtensionFileLoader))
            and issubclass(M.ExtensionFileLoader, A.ExecutionLoader))


def extension_file_loader_answers_its_file():
    loader = M.ExtensionFileLoader('extmod', '/nowhere/extmod.so')
    return (loader.get_filename('extmod') == '/nowhere/extmod.so'
            and loader.get_filename() == '/nowhere/extmod.so'
            and loader.get_code('extmod') is None
            and loader.get_source('extmod') is None
            and loader.is_package('extmod') is False)


def extension_file_loader_compares_by_name_and_path():
    a = M.ExtensionFileLoader('extmod', '/nowhere/extmod.so')
    b = M.ExtensionFileLoader('extmod', '/nowhere/extmod.so')
    c = M.ExtensionFileLoader('extmod', '/elsewhere/extmod.so')
    return a == b and hash(a) == hash(b) and a != c


def extension_file_loader_refuses_another_name():
    loader = M.ExtensionFileLoader('extmod', '/nowhere/extmod.so')
    e = _error(lambda: loader.get_filename('other'))
    return (type(e) is ImportError
            and str(e) == 'loader for extmod cannot handle other'
            and e.name == 'other')


def extension_file_loader_cannot_load_a_missing_file():
    loader = M.ExtensionFileLoader('extmod', '/nowhere/extmod.so')
    spec = importlib.util.spec_from_file_location(
        'extmod', '/nowhere/extmod.so', loader=loader)
    e = _error(lambda: loader.create_module(spec))
    return isinstance(e, ImportError) and 'extmod' not in sys.modules


def windows_registry_finder_warns_and_needs_winreg():
    with warnings.catch_warnings(record=True) as caught:
        warnings.simplefilter('always')
        e = _error(lambda: M.WindowsRegistryFinder.find_spec('json'))
    return (type(e) is NameError
            and any(w.category is DeprecationWarning for w in caught))


def machinery_lists_them():
    return {'BuiltinImporter', 'FrozenImporter', 'WindowsRegistryFinder',
            'ExtensionFileLoader'} <= set(M.__all__)


CHECKS = [
    imp_is_builtin_answers_as_cpython,
    imp_create_builtin_of_another_name_answers_none,
    imp_exec_builtin_and_exec_dynamic_answer_zero,
    imp_finds_no_frozen_module_by_an_unfrozen_name,
    imp_get_frozen_object_raises_importerror_naming_it,
    imp_is_frozen_package_raises_importerror_naming_it,
    imp_override_frozen_modules_answers_none,
    imp_import_lock_is_taken_and_released,
    imp_magic_number_token_is_util_magic_number,
    imp_source_hash_is_util_source_hash,
    imp_check_hash_based_pycs_is_default,
    builtin_importer_finds_sys,
    builtin_importer_finds_no_module_that_is_not_built_in,
    builtin_importer_refuses_to_create_another_module,
    builtin_importer_inspects_a_built_in_module,
    sys_loader_is_builtin_importer,
    builtins_loader_is_builtin_importer,
    every_built_in_module_imported_has_a_loader,
    a_built_in_spec_repr_names_its_loader,
    a_built_in_spec_equals_the_one_the_importer_finds,
    a_spec_made_with_no_loader_keeps_none,
    a_spec_loader_store_stores,
    frozen_importer_finds_no_module_that_is_not_frozen,
    frozen_importer_refuses_to_inspect_an_unfrozen_module,
    the_abcs_register_the_finders_and_loaders,
    extension_file_loader_answers_its_file,
    extension_file_loader_compares_by_name_and_path,
    extension_file_loader_refuses_another_name,
    extension_file_loader_cannot_load_a_missing_file,
    windows_registry_finder_warns_and_needs_winreg,
    machinery_lists_them,
    # Last: CPython's create_builtin of sys sets sys.__loader__ to None.
    imp_create_builtin_answers_the_module,
]


def outcome(fn):
    try:
        got = fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)
    return True if got is True else 'answered %r' % (got,)


# Filled as the module is imported; CPythonFixtureTestCase reads it.
RESULTS = {fn.__name__: outcome(fn) for fn in CHECKS}


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for _name, _got in RESULTS.items():
        if _got is True:
            print('OK  ', _name)
        else:
            print('FAIL', _name, _got)
