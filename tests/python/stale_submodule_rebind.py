"""A submodule left in sys.modules by an earlier module of its parent's name
is not bound onto a later one.

CPython binds a submodule onto its package as it imports it, and only then.
So when a test deletes sys.modules['spam'] and keeps 'spam.ham' -- as
test_importlib's test_util.uncache('spam') does -- the next, unrelated
``spam`` has no ``ham`` attribute, whatever sys.modules still holds.  Grail's
registerModule:with: bound every 'spam.*' entry onto each new 'spam', so the
next spam carried the earlier one's ham (test_importlib's
Source_ReloadTests.test_reload_location_changed and
test_reload_namespace_changed).

What still binds: a submodule imported after its package, a submodule
imported again after both were removed, and ``from pkg import sub`` for a
submodule only sys.modules holds (IMPORT_FROM's fallback to sys.modules,
which does not bind it on the package either).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib
import os
import shutil
import sys
import tempfile

_DIRS = []


def _tree(files):
    """A new directory holding files (relative path -> text); return it."""
    d = tempfile.mkdtemp()
    _DIRS.append(d)
    for rel, text in files.items():
        path = os.path.join(d, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, 'w', encoding='utf-8') as f:
            f.write(text)
    return d


def _import_from(d, name):
    sys.path.insert(0, d)
    try:
        importlib.invalidate_caches()
        return importlib.import_module(name)
    finally:
        sys.path.remove(d)


def _forget(*names):
    for n in names:
        sys.modules.pop(n, None)


def _leave_a_stale_child(pkg):
    """Import pkg.ham from a package, then drop pkg and keep pkg.ham."""
    d = _tree({pkg + '/__init__.py': '', pkg + '/ham.py': 'WHERE = "first"\n'})
    _import_from(d, pkg + '.ham')
    had = 'ham' in vars(sys.modules[pkg])
    del sys.modules[pkg]
    return had, sys.modules[pkg + '.ham']


def check_stale_child_not_bound_on_a_plain_module():
    had, stale = _leave_a_stale_child('grail_ssr_a')
    try:
        d = _tree({'grail_ssr_a.py': ''})
        m = _import_from(d, 'grail_ssr_a')
        return [had, hasattr(m, '__path__'), 'ham' in vars(m),
                sys.modules.get('grail_ssr_a.ham') is stale]
    finally:
        _forget('grail_ssr_a', 'grail_ssr_a.ham')


def check_stale_child_not_bound_on_a_new_package():
    had, stale = _leave_a_stale_child('grail_ssr_b')
    try:
        d = _tree({'grail_ssr_b/__init__.py': ''})
        m = _import_from(d, 'grail_ssr_b')
        return [had, 'ham' in vars(m), hasattr(m, 'ham')]
    finally:
        _forget('grail_ssr_b', 'grail_ssr_b.ham')


def check_stale_child_not_bound_on_a_namespace_package():
    had, stale = _leave_a_stale_child('grail_ssr_c')
    try:
        d = _tree({'grail_ssr_c/other.txt': ''})
        m = _import_from(d, 'grail_ssr_c')
        return [had, getattr(m, '__file__', None), 'ham' in vars(m)]
    finally:
        _forget('grail_ssr_c', 'grail_ssr_c.ham')


def check_a_submodule_imported_after_its_package_is_bound():
    try:
        d = _tree({'grail_ssr_d/__init__.py': '', 'grail_ssr_d/sub.py': ''})
        _import_from(d, 'grail_ssr_d')
        sub = _import_from(d, 'grail_ssr_d.sub')
        pkg = sys.modules['grail_ssr_d']
        return [getattr(pkg, 'sub', None) is sub]
    finally:
        _forget('grail_ssr_d', 'grail_ssr_d.sub')


def check_a_submodule_imported_again_is_bound_on_the_new_package():
    try:
        d = _tree({'grail_ssr_e/__init__.py': '', 'grail_ssr_e/sub.py': ''})
        first = _import_from(d, 'grail_ssr_e.sub')
        _forget('grail_ssr_e', 'grail_ssr_e.sub')
        second = _import_from(d, 'grail_ssr_e.sub')
        pkg = sys.modules['grail_ssr_e']
        return [second is not first, getattr(pkg, 'sub', None) is second]
    finally:
        _forget('grail_ssr_e', 'grail_ssr_e.sub')


def check_from_import_finds_a_submodule_only_sys_modules_holds():
    had, stale = _leave_a_stale_child('grail_ssr_f')
    try:
        d = _tree({'grail_ssr_f/__init__.py': ''})
        sys.path.insert(0, d)
        try:
            importlib.invalidate_caches()
            ns = {}
            exec('from grail_ssr_f import ham', ns)
        finally:
            sys.path.remove(d)
        pkg = sys.modules['grail_ssr_f']
        return [ns['ham'] is stale, ns['ham'].WHERE, 'ham' in vars(pkg)]
    finally:
        _forget('grail_ssr_f', 'grail_ssr_f.ham')


def _results():
    checks = {
        'stale_child_not_bound_on_a_plain_module':
            check_stale_child_not_bound_on_a_plain_module,
        'stale_child_not_bound_on_a_new_package':
            check_stale_child_not_bound_on_a_new_package,
        'stale_child_not_bound_on_a_namespace_package':
            check_stale_child_not_bound_on_a_namespace_package,
        'a_submodule_imported_after_its_package_is_bound':
            check_a_submodule_imported_after_its_package_is_bound,
        'a_submodule_imported_again_is_bound_on_the_new_package':
            check_a_submodule_imported_again_is_bound_on_the_new_package,
        'from_import_finds_a_submodule_only_sys_modules_holds':
            check_from_import_finds_a_submodule_only_sys_modules_holds,
    }
    out = {}
    try:
        for name, check in checks.items():
            try:
                out[name] = check()
            except Exception as e:
                out[name] = 'raised %s: %s' % (type(e).__name__, e)
    finally:
        for d in _DIRS:
            shutil.rmtree(d, ignore_errors=True)
    return out


EXPECTED = {
    'stale_child_not_bound_on_a_plain_module': [True, False, False, True],
    'stale_child_not_bound_on_a_new_package': [True, False, False],
    'stale_child_not_bound_on_a_namespace_package': [True, None, False],
    'a_submodule_imported_after_its_package_is_bound': [True],
    'a_submodule_imported_again_is_bound_on_the_new_package': [True, True],
    'from_import_finds_a_submodule_only_sys_modules_holds': [True, 'first', False],
}

# One run: _results() removes the directories it made.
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
