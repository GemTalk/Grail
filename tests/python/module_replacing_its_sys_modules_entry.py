"""A module that replaces its own sys.modules entry is what its import binds.

``sys.modules[__name__] = other`` in a module's body makes ``other`` the
module: CPython's _load_unlocked reads the entry back once the body has run,
and every import answers that, the one that ran the body included.  Grail's
import answered the module object it built for the file, so the first import
bound the module the body replaced, and only later ones got the replacement
(GemTalk/Grail#3428).

CPython's decimal.py is that idiom: with no _decimal it runs
``sys.modules[__name__] = _pydecimal``.  Grail's decimal.py star-imported
_pydecimal instead, so sys.modules['decimal'] was a module of its own, whose
__file__ is not where decimal's classes are, and inspect.getsource of them
failed (test_inspect test_getsource_stdlib_decimal).

The decimal checks hold under CPython with _decimal or without it: the
pure-Python arm is loaded with _decimal blocked, as the test does.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib
import inspect
import os
import pickle
import sys
import tempfile

from test.support import import_helper, swap_item


def _package(files):
    """A throwaway directory of modules on sys.path; answers its path."""
    root = tempfile.mkdtemp()
    for rel, text in files.items():
        path = os.path.join(root, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, 'w') as f:
            f.write(text)
    sys.path.insert(0, root)
    return root


def _swapping(name, impl, impl_text):
    return {
        name + '.py': ('import sys\nimport %s\nsys.modules[__name__] = %s\n'
                       % (impl, impl)),
        impl + '.py': impl_text,
    }


def check_plain_import_of_decimal_has_its_names():
    # Where decimal is deployed, this import binds it without running its body,
    # so nothing replaces its sys.modules entry: it has to bind _pydecimal
    # itself, not the module decimal.py builds, which holds only ``sys`` and
    # ``_pydecimal``.
    import decimal
    names = vars(decimal)
    return ['Decimal' in names, 'getcontext' in names, decimal.Decimal.__module__]


def check_import_binds_the_replacement():
    root = _package(_swapping('rsm_swap', '_rsm_swapimpl', 'value = 42\n'))
    try:
        import rsm_swap
        first = [rsm_swap.__name__, rsm_swap is sys.modules['_rsm_swapimpl'],
                 rsm_swap.value]
        import rsm_swap as again
        return first + [again is rsm_swap]
    finally:
        sys.path.remove(root)


def check_import_module_answers_the_replacement():
    root = _package(_swapping('rsm_api', '_rsm_apiimpl', 'value = 7\n'))
    try:
        m = importlib.import_module('rsm_api')
        return [m.__name__, m is sys.modules['rsm_api'], m.value]
    finally:
        sys.path.remove(root)


def check_from_import_reads_the_replacement():
    root = _package(_swapping('rsm_from', '_rsm_fromimpl', 'only_here = 3\n'))
    try:
        from rsm_from import only_here
        return only_here
    finally:
        sys.path.remove(root)


def check_a_submodule_replacement_is_bound_on_its_package():
    root = _package({
        'rsm_pkg/__init__.py': '',
        'rsm_pkg/sub.py': ('import sys\nimport _rsm_subimpl\n'
                           'sys.modules[__name__] = _rsm_subimpl\n'),
        '_rsm_subimpl.py': 'value = 5\n',
    })
    try:
        import rsm_pkg.sub
        impl = sys.modules['_rsm_subimpl']
        from rsm_pkg import sub
        return [rsm_pkg.sub is impl, sub is impl, sys.modules['rsm_pkg.sub'] is impl]
    finally:
        sys.path.remove(root)


def check_a_star_import_reads_the_replacement():
    root = _package(_swapping('rsm_star', '_rsm_starimpl',
                              "__all__ = ['alpha']\nalpha = 1\nbeta = 2\n"))
    try:
        ns = {}
        exec('from rsm_star import *', ns)
        ns.pop('__builtins__', None)
        return sorted(ns)
    finally:
        sys.path.remove(root)


def check_a_compiled_star_import_reads_the_replacement():
    files = _swapping('rsm_cstar', '_rsm_cstarimpl',
                      "__all__ = ['gamma']\ngamma = 'g'\n")
    files['rsm_cstar_user.py'] = 'from rsm_cstar import *\nresult = gamma\n'
    root = _package(files)
    try:
        import rsm_cstar_user
        return rsm_cstar_user.result
    finally:
        sys.path.remove(root)


def _pure_decimal():
    return import_helper.import_fresh_module('decimal', blocked=['_decimal'])


def check_pure_decimal_is_pydecimal():
    d = _pure_decimal()
    return [d.__name__, os.path.basename(d.__file__), d.Decimal.__module__,
            d is sys.modules['_pydecimal']]


def check_getsource_of_pure_decimal():
    d = _pure_decimal()
    with swap_item(sys.modules, 'decimal', d):
        src = inspect.getsource(d.Decimal)
        lines, lineno = inspect.getsourcelines(d.Decimal)
    return [lines[0], src.splitlines(True) == lines]


def check_from_decimal_star():
    ns = {}
    exec('from decimal import *', ns)
    return ['Decimal' in ns, 'getcontext' in ns, 'sys' in ns, '_pydecimal' in ns]


def check_a_compiled_from_decimal_star():
    root = _package({
        'rsm_decimal_user.py': ("from decimal import *\n"
                                "result = str(Decimal('1.10') + Decimal('2.205'))\n"),
    })
    try:
        import rsm_decimal_user
        return rsm_decimal_user.result
    finally:
        sys.path.remove(root)


def check_decimal_pickles_by_reference():
    import decimal
    d = decimal.Decimal('1.5')
    back = pickle.loads(pickle.dumps(d))
    return [back == d, type(back) is decimal.Decimal]


def _results():
    checks = {
        'plain_import_of_decimal_has_its_names': check_plain_import_of_decimal_has_its_names,
        'import_binds_the_replacement': check_import_binds_the_replacement,
        'import_module_answers_the_replacement': check_import_module_answers_the_replacement,
        'from_import_reads_the_replacement': check_from_import_reads_the_replacement,
        'a_submodule_replacement_is_bound_on_its_package': check_a_submodule_replacement_is_bound_on_its_package,
        'a_star_import_reads_the_replacement': check_a_star_import_reads_the_replacement,
        'a_compiled_star_import_reads_the_replacement': check_a_compiled_star_import_reads_the_replacement,
        'pure_decimal_is_pydecimal': check_pure_decimal_is_pydecimal,
        'getsource_of_pure_decimal': check_getsource_of_pure_decimal,
        'from_decimal_star': check_from_decimal_star,
        'a_compiled_from_decimal_star': check_a_compiled_from_decimal_star,
        'decimal_pickles_by_reference': check_decimal_pickles_by_reference,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'plain_import_of_decimal_has_its_names': [True, True, 'decimal'],
    'import_binds_the_replacement': ['_rsm_swapimpl', True, 42, True],
    'import_module_answers_the_replacement': ['_rsm_apiimpl', True, 7],
    'from_import_reads_the_replacement': 3,
    'a_submodule_replacement_is_bound_on_its_package': [True, True, True],
    'a_star_import_reads_the_replacement': ['alpha'],
    'a_compiled_star_import_reads_the_replacement': 'g',
    'pure_decimal_is_pydecimal': ['decimal', '_pydecimal.py', 'decimal', True],
    'getsource_of_pure_decimal': ['class Decimal(object):\n', True],
    'from_decimal_star': [True, True, False, False],
    'a_compiled_from_decimal_star': '3.305',
    'decimal_pickles_by_reference': [True, True],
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
