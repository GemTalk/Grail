"""__import__ takes any iterable as a fromlist, survives names too long to be
Symbols, and finds what sys.modules already holds before importing parents.

Three defects, each of which ended the program or answered the wrong module:

* A fromlist that is an iterator was sent __len__, which an iterator does not
  have: an uncatchable MessageNotUnderstood (#2844).  CPython only asks whether
  the fromlist is true, then iterates it once, so an iterator counts as
  non-empty even when it yields nothing.
* A module name of more than 1024 characters was made a Symbol, which GemStone
  refuses with an error no Python handler sees (#2845).
* Grail imported a dotted name's parents before looking the whole name up in
  sys.modules, where CPython's _find_and_load looks first; and with no
  fromlist, a relative import answered the top of the absolute name, where
  CPython answers the package the name's first component names (and a KeyError
  when sys.modules lacks it).

test_importlib's test_fromlist and test_malicious_relative_import met the first
two inside util.import_state, whose restoring ``finally'' then never ran: the
rest of the module ran with a mock importer as its only finder.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import os
import shutil
import sys
import tempfile
import warnings

EXPECTED = {
    'iterator_fromlist_on_a_module': True,
    'iterator_fromlist_loads_submodules':
        ('grail_import_fix_pkg', True, False),
    'generator_fromlist_loads_submodules': ('grail_import_fix_pkg', True),
    'empty_iterator_fromlist_answers_the_leaf': 'grail_import_fix_pkg.three',
    'empty_list_fromlist_answers_the_top': 'grail_import_fix_pkg',
    'bytes_item_in_an_iterator_fromlist':
        ('TypeError', "Item in ``from list'' must be str, not bytes"),
    'long_name_is_not_found': ('ModuleNotFoundError', True),
    'long_name_via_import_module': 'ModuleNotFoundError',
    'long_dotted_name_reports_its_missing_parent':
        ('ModuleNotFoundError', 'grail_nopkg_zz'),
    'long_name_in_sys_modules_is_found': True,
    'whole_name_found_before_its_parents': True,
    'relative_cut_off_missing_is_a_key_error':
        ('KeyError', '"\'grail_rel_a.bb\' not in sys.modules as expected"'),
    'relative_cut_off_found': 'BB',
    'relative_undotted_name_answers_the_module': 'grail_import_fix_pkg.one',
    'malicious_relative_import': ('KeyError', True),
}

PKG = 'grail_import_fix_pkg'
LONG = 'x' * 2000


def _raised(fn):
    try:
        fn()
    except BaseException as exc:
        return exc
    return None


def _shape(exc):
    if exc is None:
        return 'no exception'
    return (type(exc).__name__, str(exc)[:80])


def _make_package():
    root = tempfile.mkdtemp()
    pkg = os.path.join(root, PKG)
    os.mkdir(pkg)
    with open(os.path.join(pkg, '__init__.py'), 'w') as f:
        f.write('')
    for sub in ('one', 'two', 'three'):
        with open(os.path.join(pkg, sub + '.py'), 'w') as f:
            f.write('NAME = %r\n' % sub)
    return root


def _forget():
    for name in list(sys.modules):
        if name == PKG or name.startswith(PKG + '.') or name.startswith(
                ('grail_nopkg_', 'grail_rel_', LONG[:10])):
            del sys.modules[name]


def _iterator_fromlist_on_a_module():
    return __import__('os', fromlist=iter(['path'])) is os


def _iterator_fromlist_loads_submodules():
    mod = __import__(PKG, fromlist=iter(['one']))
    return (mod.__name__, PKG + '.one' in sys.modules, PKG + '.two' in sys.modules)


def _generator_fromlist_loads_submodules():
    mod = __import__(PKG, fromlist=(n for n in ['two']))
    return (mod.__name__, PKG + '.two' in sys.modules)


def _empty_iterator_fromlist_answers_the_leaf():
    return __import__(PKG + '.three', fromlist=iter([])).__name__


def _empty_list_fromlist_answers_the_top():
    return __import__(PKG + '.three', fromlist=[]).__name__


def _bytes_item_in_an_iterator_fromlist():
    with warnings.catch_warnings():
        warnings.simplefilter('error', BytesWarning)
        return _shape(_raised(lambda: __import__(PKG, fromlist=iter([b'one']))))


def _long_name_is_not_found():
    exc = _raised(lambda: __import__(LONG))
    return (type(exc).__name__, getattr(exc, 'name', None) == LONG)


def _long_name_via_import_module():
    import importlib
    exc = _raised(lambda: importlib.import_module('y' * 1100))
    return type(exc).__name__


def _long_dotted_name_reports_its_missing_parent():
    exc = _raised(lambda: __import__('grail_nopkg_zz.' + LONG))
    return (type(exc).__name__, getattr(exc, 'name', None))


def _long_name_in_sys_modules_is_found():
    marker = object()
    sys.modules[LONG] = marker
    try:
        return __import__(LONG) is marker
    finally:
        del sys.modules[LONG]


def _whole_name_found_before_its_parents():
    marker = type('M', (), {})()
    sys.modules['grail_nopkg_q.sub'] = marker
    try:
        return __import__('grail_nopkg_q.sub', fromlist=['x']) is marker
    finally:
        del sys.modules['grail_nopkg_q.sub']


def _relative_cut_off_missing_is_a_key_error():
    sys.modules['grail_rel_a.bb.c'] = {}
    try:
        exc = _raised(lambda: __import__(
            'bb.c', {'__package__': 'grail_rel_a'}, level=1))
        return (type(exc).__name__, str(exc))
    finally:
        del sys.modules['grail_rel_a.bb.c']


def _relative_cut_off_found():
    sys.modules['grail_rel_a.bb.c'] = {}
    sys.modules['grail_rel_a.bb'] = 'BB'
    try:
        return __import__('bb.c', {'__package__': 'grail_rel_a'}, level=1)
    finally:
        del sys.modules['grail_rel_a.bb.c']
        del sys.modules['grail_rel_a.bb']


def _relative_undotted_name_answers_the_module():
    mod = __import__('one', {'__package__': PKG, '__name__': PKG}, level=1)
    return mod.__name__


def _malicious_relative_import():
    # test_importlib's test_malicious_relative_import (gh-134100).
    loooong = ''.ljust(0x23000, 'b')
    name = f'grail_rel_m.{loooong}.c'
    sys.modules[name] = {}
    try:
        exc = _raised(lambda: __import__(
            f'{loooong}.c', {'__package__': 'grail_rel_m'}, level=1))
        text = str(exc)
        return (type(exc).__name__,
                text == repr("'grail_rel_m.%s' not in sys.modules as expected"
                             % loooong))
    finally:
        del sys.modules[name]


CHECKS = [
    ('iterator_fromlist_on_a_module', _iterator_fromlist_on_a_module),
    ('iterator_fromlist_loads_submodules', _iterator_fromlist_loads_submodules),
    ('generator_fromlist_loads_submodules', _generator_fromlist_loads_submodules),
    ('empty_iterator_fromlist_answers_the_leaf',
     _empty_iterator_fromlist_answers_the_leaf),
    ('empty_list_fromlist_answers_the_top', _empty_list_fromlist_answers_the_top),
    ('bytes_item_in_an_iterator_fromlist', _bytes_item_in_an_iterator_fromlist),
    ('long_name_is_not_found', _long_name_is_not_found),
    ('long_name_via_import_module', _long_name_via_import_module),
    ('long_dotted_name_reports_its_missing_parent',
     _long_dotted_name_reports_its_missing_parent),
    ('long_name_in_sys_modules_is_found', _long_name_in_sys_modules_is_found),
    ('whole_name_found_before_its_parents', _whole_name_found_before_its_parents),
    ('relative_cut_off_missing_is_a_key_error',
     _relative_cut_off_missing_is_a_key_error),
    ('relative_cut_off_found', _relative_cut_off_found),
    ('relative_undotted_name_answers_the_module',
     _relative_undotted_name_answers_the_module),
    ('malicious_relative_import', _malicious_relative_import),
]


def _results():
    out = {}
    root = _make_package()
    sys.path.insert(0, root)
    try:
        for key, check in CHECKS:
            try:
                out[key] = check()
            except BaseException as exc:
                out[key] = 'raised %s: %s' % (type(exc).__name__, str(exc)[:80])
    finally:
        sys.path.remove(root)
        _forget()
        shutil.rmtree(root, ignore_errors=True)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
