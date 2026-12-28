"""sys.builtin_module_names agrees with the modules whose spec is built-in.

Which modules are built in differs between CPython and Grail: CPython
compiles some into the interpreter and builds others (zlib, math, _socket) as
extension modules, and Grail implements its built-in modules in Smalltalk.
So these checks never ask whether a given name is built in.  They check what
holds in both: a name in sys.builtin_module_names is one that _imp,
BuiltinImporter and the imported module all call built-in, and a loaded
module whose spec says built-in is in sys.builtin_module_names.

Grail kept an eight-name literal, two of them .py modules (fractions,
importlib), and left out zlib, json and the other modules whose own spec
says built-in, so BuiltinImporter and _imp.is_builtin refused them (#3448).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import _imp
import importlib
import importlib.machinery
import importlib.util
import sys

_NAMES = sys.builtin_module_names
_BI = importlib.machinery.BuiltinImporter


def check_the_tuple_is_sorted_strings():
    names = list(_NAMES)
    return [type(_NAMES).__name__,
            all(type(n) is str for n in names),
            names == sorted(names),
            len(set(names)) == len(names),
            any('.' in n for n in names)]


def check_imp_calls_every_listed_name_built_in():
    return [n for n in _NAMES if not _imp.is_builtin(n)]


def check_builtin_importer_finds_every_listed_name():
    out = []
    for n in _NAMES:
        spec = _BI.find_spec(n)
        if spec is None or spec.origin != 'built-in':
            out.append(n)
    return out


def check_every_listed_module_imports_as_built_in():
    out = []
    for n in _NAMES:
        m = importlib.import_module(n)
        spec = getattr(m, '__spec__', None)
        if getattr(spec, 'origin', None) != 'built-in' or hasattr(m, '__file__'):
            out.append(n)
    return out


def check_loaded_built_in_modules_are_listed():
    # Under its own spec's name, which is the key a CPython built-in always
    # has: Grail seeds _grail_posixpath with a helper module that answers
    # posixpath's name, so the functions posixpath.py takes from it report
    # posixpath.  Top-level names only: CPython has no built-in submodule.
    out = []
    for n, m in list(sys.modules.items()):
        spec = getattr(m, '__spec__', None)
        if '.' in n or getattr(spec, 'name', None) != n:
            continue
        if getattr(spec, 'origin', None) == 'built-in' and n not in _NAMES:
            out.append(n)
    return sorted(out)


def check_listing_agrees_with_the_spec():
    out = []
    for n in ('zlib', 'json', 'math', 'os', 'time', 'struct'):
        m = importlib.import_module(n)
        out.append((n in _NAMES) == (m.__spec__.origin == 'built-in'))
    return out


def check_builtin_importer_agrees_with_find_spec():
    out = []
    for n in ('fractions', 'importlib', 'zlib', 'json', '_socket', 'numbers', 'enum'):
        spec = importlib.util.find_spec(n)
        out.append((_BI.find_spec(n) is not None) == (spec is not None and spec.origin == 'built-in'))
    return out


def _results():
    checks = {
        'the_tuple_is_sorted_strings': check_the_tuple_is_sorted_strings,
        'imp_calls_every_listed_name_built_in': check_imp_calls_every_listed_name_built_in,
        'builtin_importer_finds_every_listed_name': check_builtin_importer_finds_every_listed_name,
        'every_listed_module_imports_as_built_in': check_every_listed_module_imports_as_built_in,
        'loaded_built_in_modules_are_listed': check_loaded_built_in_modules_are_listed,
        'listing_agrees_with_the_spec': check_listing_agrees_with_the_spec,
        'builtin_importer_agrees_with_find_spec': check_builtin_importer_agrees_with_find_spec,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'the_tuple_is_sorted_strings': ['tuple', True, True, True, False],
    'imp_calls_every_listed_name_built_in': [],
    'builtin_importer_finds_every_listed_name': [],
    'every_listed_module_imports_as_built_in': [],
    'loaded_built_in_modules_are_listed': [],
    'listing_agrees_with_the_spec': [True, True, True, True, True, True],
    'builtin_importer_agrees_with_find_spec': [True, True, True, True, True, True, True],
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
