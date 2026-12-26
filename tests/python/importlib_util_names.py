"""importlib.util's public names are CPython's (#3286).

test_importlib's TestModuleAll.test_util counts a public name of
importlib.util as the module's own when its __module__ is 'importlib.util', or
when it has no __module__ and is not a module, and compares those with
__all__.  Grail's util imported ModuleSpec, which CPython's util has no such
name for (and Grail's ModuleSpec has no __module__), and re-exported
importlib's own find_spec, whose __module__ is 'importlib'.  util now defines
find_spec itself, with CPython's signature, over importlib's search.

That change turned an import into a def, which a deployed module rebuilt in
place used to ignore: the old import's value kept answering (#3047).  So on a
database that had the previous util, find_spec stayed importlib's until the
rebuild drop learned to clear it.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib
import importlib.util as util
import inspect
import os
import sys
import tempfile
import types


def _own_public_names(module):
    # support.check__all__'s test, without its extras.
    out = set()
    for name in dir(module):
        if name.startswith('_'):
            continue
        obj = getattr(module, name)
        if (getattr(obj, '__module__', None) == module.__name__ or
                (not hasattr(obj, '__module__') and
                 not isinstance(obj, types.ModuleType))):
            out.add(name)
    return out


# The names test_util adds to what it detects: util's imports from
# importlib.abc, importlib._bootstrap and importlib._bootstrap_external.
_EXTRA = {'Loader', 'MAGIC_NUMBER', 'cache_from_source', 'decode_source',
          'module_from_spec', 'source_from_cache', 'spec_from_file_location',
          'spec_from_loader'}


def check_all_matches_the_public_names():
    expected = _own_public_names(util) | _EXTRA
    return [sorted(set(util.__all__) - expected),
            sorted(expected - set(util.__all__))]


def check_find_spec_is_utils_own():
    return [util.find_spec.__module__, util.find_spec.__name__,
            util.find_spec.__qualname__]


def check_find_spec_signature():
    return str(inspect.signature(util.find_spec))


def check_no_module_spec_name():
    return [hasattr(util, 'ModuleSpec'), 'ModuleSpec' in util.__all__]


def check_finds_a_module():
    spec = util.find_spec('json')
    return [spec.name, spec.submodule_search_locations is not None]


def check_none_for_a_missing_module():
    return util.find_spec('grail_no_such_module_3286')


def check_a_submodule_imports_its_parent():
    # A package of its own, so nothing has imported it before.
    with tempfile.TemporaryDirectory() as root:
        pkg = os.path.join(root, 'grail_fs_pkg_3286')
        os.mkdir(pkg)
        for name in ('__init__.py', 'sub.py'):
            with open(os.path.join(pkg, name), 'w') as f:
                f.write('X = 1\n')
        sys.path.insert(0, root)
        try:
            before = 'grail_fs_pkg_3286' in sys.modules
            spec = util.find_spec('grail_fs_pkg_3286.sub')
            return [before, spec.name, os.path.basename(spec.origin),
                    'grail_fs_pkg_3286' in sys.modules,
                    'grail_fs_pkg_3286.sub' in sys.modules]
        finally:
            sys.path.remove(root)


def check_a_relative_name_needs_a_package():
    try:
        util.find_spec('.util')
    except ImportError as e:
        return [type(e).__name__, str(e)]
    return 'no error'


def check_a_relative_name_with_its_package():
    return util.find_spec('.util', 'importlib').name


def check_a_loaded_module_answers_its_spec():
    return util.find_spec('importlib.util') is util.__spec__


def check_a_spec_of_none_is_an_error():
    name = 'grail_spec_none_3286'
    mod = types.ModuleType(name)
    mod.__spec__ = None
    sys.modules[name] = mod
    try:
        util.find_spec(name)
    except ValueError as e:
        return str(e)
    finally:
        del sys.modules[name]
    return 'no error'


def check_a_none_entry_answers_none():
    name = 'grail_none_entry_3286'
    sys.modules[name] = None
    try:
        return util.find_spec(name)
    finally:
        del sys.modules[name]


def _results():
    checks = {
        'all_matches_the_public_names': check_all_matches_the_public_names,
        'find_spec_is_utils_own': check_find_spec_is_utils_own,
        'find_spec_signature': check_find_spec_signature,
        'no_module_spec_name': check_no_module_spec_name,
        'finds_a_module': check_finds_a_module,
        'none_for_a_missing_module': check_none_for_a_missing_module,
        'a_submodule_imports_its_parent': check_a_submodule_imports_its_parent,
        'a_relative_name_needs_a_package': check_a_relative_name_needs_a_package,
        'a_relative_name_with_its_package': check_a_relative_name_with_its_package,
        'a_loaded_module_answers_its_spec': check_a_loaded_module_answers_its_spec,
        'a_spec_of_none_is_an_error': check_a_spec_of_none_is_an_error,
        'a_none_entry_answers_none': check_a_none_entry_answers_none,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'all_matches_the_public_names': [[], []],
    'find_spec_is_utils_own': ['importlib.util', 'find_spec', 'find_spec'],
    'find_spec_signature': '(name, package=None)',
    'no_module_spec_name': [False, False],
    'finds_a_module': ['json', True],
    'none_for_a_missing_module': None,
    'a_submodule_imports_its_parent': [False, 'grail_fs_pkg_3286.sub', 'sub.py', True, False],
    'a_relative_name_needs_a_package': ['ImportError', "no package specified for '.util' (required for relative module names)"],
    'a_relative_name_with_its_package': 'importlib.util',
    'a_loaded_module_answers_its_spec': True,
    'a_spec_of_none_is_an_error': 'grail_spec_none_3286.__spec__ is None',
    'a_none_entry_answers_none': None,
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
