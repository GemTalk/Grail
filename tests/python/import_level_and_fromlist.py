"""__import__'s level and fromlist, as CPython reads them.

* A negative level is ``ValueError: level must be >= 0``, checked before the
  empty name.  Grail ignored it and imported the name absolutely.
* A fromlist entry that sys.modules blocks with None halts the import with
  ModuleNotFoundError naming the submodule; CPython's _handle_fromlist passes
  over only a submodule that does not exist.  Grail passed over both.
* ``*`` in a fromlist stands for the package's __all__: each name there is
  imported as a submodule when the package lacks it, a non-str item is a
  TypeError naming ``<package>.__all__``, and a ``*`` inside __all__ means
  nothing.  Grail passed over ``*``.
* test.support.import_helper.import_fresh_module raises when the NAMED module
  cannot be imported, and answers None only when a ``fresh=`` module cannot.
  Grail answered None for both.

Every check holds under CPython 3.14.
"""

import importlib
import os
import shutil
import sys
import tempfile
import types

from test.support import import_helper

ROOT = tempfile.mkdtemp()


def _package(name, init='', **submodules):
    """A package ``name`` on disk under ROOT, with ``init`` as its __init__
    and each keyword a submodule holding that source."""
    os.mkdir(os.path.join(ROOT, name))
    with open(os.path.join(ROOT, name, '__init__.py'), 'w') as f:
        f.write(init)
    for sub, source in submodules.items():
        with open(os.path.join(ROOT, name, sub + '.py'), 'w') as f:
            f.write(source)
    # The FileFinder for ROOT caches its listing until ROOT's mtime changes,
    # and Linux takes that mtime from a clock that moves once per tick.
    importlib.invalidate_caches()


def _import(name, fromlist):
    sys.path.insert(0, ROOT)
    try:
        return __import__(name, fromlist=fromlist)
    finally:
        sys.path.remove(ROOT)


def _forget(name):
    for key in [k for k in sys.modules if k == name or k.startswith(name + '.')]:
        del sys.modules[key]


def _raised(thunk):
    try:
        thunk()
    except Exception as e:
        return e
    return None


def a_negative_level_is_a_value_error():
    e = _raised(lambda: __import__('os', globals(), level=-1))
    return type(e) is ValueError and str(e) == 'level must be >= 0'


def a_negative_level_is_checked_before_the_empty_name():
    e = _raised(lambda: __import__('', globals(), level=-1))
    return type(e) is ValueError and str(e) == 'level must be >= 0'


def an_empty_name_at_level_zero_is_still_a_value_error():
    e = _raised(lambda: __import__('', globals(), level=0))
    return type(e) is ValueError and str(e) == 'Empty module name'


def a_blocked_fromlist_entry_halts_the_import():
    mod = types.ModuleType('ilf_fine')
    mod.__path__ = []
    sys.modules['ilf_fine'] = mod
    sys.modules['ilf_fine.bogus'] = None
    try:
        e = _raised(lambda: __import__('ilf_fine', fromlist=['bogus']))
    finally:
        _forget('ilf_fine')
    return (type(e) is ModuleNotFoundError and e.name == 'ilf_fine.bogus'
            and str(e) == 'import of ilf_fine.bogus halted; None in sys.modules')


def a_blocked_entry_the_package_already_has_is_not_imported():
    mod = types.ModuleType('ilf_has')
    mod.__path__ = []
    mod.bogus = 7
    sys.modules['ilf_has'] = mod
    sys.modules['ilf_has.bogus'] = None
    try:
        got = __import__('ilf_has', fromlist=['bogus'])
    finally:
        _forget('ilf_has')
    return got is mod


def a_missing_fromlist_entry_is_passed_over():
    _package('ilf_missing')
    try:
        got = _import('ilf_missing', ['nothing_here'])
        return got.__name__ == 'ilf_missing' and not hasattr(got, 'nothing_here')
    finally:
        _forget('ilf_missing')


def a_star_imports_the_submodules_all_names():
    _package('ilf_star', "__all__ = ['sub']\n", sub='X = 1\n', other='Y = 2\n')
    try:
        got = _import('ilf_star', ['*'])
        return (got.sub.__name__ == 'ilf_star.sub' and got.sub.X == 1
                and 'ilf_star.other' not in sys.modules)
    finally:
        _forget('ilf_star')


def a_star_in_a_tuple_imports_them_too():
    _package('ilf_tuple', "__all__ = ('sub',)\n", sub='X = 1\n')
    try:
        return _import('ilf_tuple', ('*',)).sub.__name__ == 'ilf_tuple.sub'
    finally:
        _forget('ilf_tuple')


def a_star_beside_other_names_imports_both():
    _package('ilf_both', "__all__ = ['one']\n", one='', two='')
    try:
        got = _import('ilf_both', ['two', '*'])
        return (got.one.__name__, got.two.__name__) == ('ilf_both.one', 'ilf_both.two')
    finally:
        _forget('ilf_both')


def a_star_inside_all_means_nothing():
    _package('ilf_inner', "__all__ = ['*']\n")
    try:
        got = _import('ilf_inner', ['*'])
        return got.__name__ == 'ilf_inner' and not hasattr(got, '*')
    finally:
        _forget('ilf_inner')


def a_name_in_all_with_no_submodule_is_passed_over():
    _package('ilf_absent', "__all__ = ['ghost']\n")
    try:
        got = _import('ilf_absent', ['*'])
        return got.__name__ == 'ilf_absent' and not hasattr(got, 'ghost')
    finally:
        _forget('ilf_absent')


def a_non_str_in_all_is_a_type_error_naming_all():
    _package('ilf_bytes', "__all__ = [b'attr']\n")
    try:
        e = _raised(lambda: _import('ilf_bytes', ['*']))
    finally:
        _forget('ilf_bytes')
    return (type(e) is TypeError
            and str(e) == 'Item in ilf_bytes.__all__ must be str, not bytes')


def a_non_str_in_the_fromlist_is_a_type_error_naming_it():
    _package('ilf_fl')
    try:
        e = _raised(lambda: _import('ilf_fl', [b'attr']))
    finally:
        _forget('ilf_fl')
    return (type(e) is TypeError
            and str(e) == "Item in ``from list'' must be str, not bytes")


def import_fresh_module_raises_for_a_missing_module():
    e = _raised(lambda: import_helper.import_fresh_module('ilf_no_such_module'))
    return type(e) is ModuleNotFoundError and e.name == 'ilf_no_such_module'


def import_fresh_module_answers_none_for_a_missing_fresh_module():
    return import_helper.import_fresh_module('os', fresh=['ilf_no_such_accel']) is None


CHECKS = [
    a_negative_level_is_a_value_error,
    a_negative_level_is_checked_before_the_empty_name,
    an_empty_name_at_level_zero_is_still_a_value_error,
    a_blocked_fromlist_entry_halts_the_import,
    a_blocked_entry_the_package_already_has_is_not_imported,
    a_missing_fromlist_entry_is_passed_over,
    a_star_imports_the_submodules_all_names,
    a_star_in_a_tuple_imports_them_too,
    a_star_beside_other_names_imports_both,
    a_star_inside_all_means_nothing,
    a_name_in_all_with_no_submodule_is_passed_over,
    a_non_str_in_all_is_a_type_error_naming_all,
    a_non_str_in_the_fromlist_is_a_type_error_naming_it,
    import_fresh_module_raises_for_a_missing_module,
    import_fresh_module_answers_none_for_a_missing_fresh_module,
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
