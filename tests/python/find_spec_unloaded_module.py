"""Fixture: find_spec finds a module that has been taken out of sys.modules.

Grail implements some stdlib modules (math, html, datetime, ...) in Smalltalk,
so they have no source file.  Once one was out of sys.modules, find_spec could
not find it: math answered None, and html a namespace package made of the
directory that holds its submodules.  ``import math`` still worked, so only
code that asks for the spec failed: module_from_spec, and LazyLoader's
documented recipe (#3500).  The modules Grail's C code provides (_bisect,
_statistics, _sre) were not found either, and the loader their spec named
refused them (#3603).

Every check is about what CPython and Grail share.  Where a module comes from
(its loader and origin) is not compared: CPython reads html from a file.
"""

import importlib
import importlib.util
import os
import sys
import tempfile

NAMES = ('math', 'cmath', 'html', 'zlib', 'datetime', 'enum', 'functools',
         '_bisect', '_statistics', '_sre')


def raised(body):
    try:
        return body()
    except Exception as exc:
        return f'{type(exc).__name__}: {exc}'


def without(name, body):
    """body() while ``name`` is not in sys.modules."""
    module = importlib.import_module(name)
    del sys.modules[name]
    try:
        return raised(body)
    finally:
        sys.modules[name] = module


def has_loader(name):
    spec = importlib.util.find_spec(name)
    return [spec.name, spec.loader is not None, spec.origin is not None,
            hasattr(spec.loader, 'exec_module')]


def found_as_imported(name):
    own = importlib.import_module(name).__spec__
    spec = without(name, lambda: importlib.util.find_spec(name))
    return [spec.name == own.name, type(spec.loader) is type(own.loader),
            spec.origin == own.origin, spec.has_location == own.has_location,
            spec.submodule_search_locations == own.submodule_search_locations,
            spec.parent == own.parent]


def on_meta_path(name):
    return any(finder.find_spec(name, None) is not None
               for finder in sys.meta_path)


def from_spec(name, attribute):
    module = importlib.util.module_from_spec(importlib.util.find_spec(name))
    module.__spec__.loader.exec_module(module)
    return [module.__name__, hasattr(module, attribute)]


def lazy_import(name, attribute):
    """The recipe in the importlib documentation."""
    spec = importlib.util.find_spec(name)
    loader = importlib.util.LazyLoader(spec.loader)
    spec.loader = loader
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    loader.exec_module(module)
    return [module.__name__, hasattr(module, attribute),
            module.__spec__.loader is not loader]


def find_leaves_it_unloaded(name):
    importlib.util.find_spec(name)
    return name in sys.modules


def submodule_of_html():
    import html.parser
    parser = sys.modules.pop('html.parser')
    try:
        spec = importlib.util.find_spec('html.parser')
        return [spec.name, os.path.basename(spec.origin)]
    finally:
        sys.modules['html.parser'] = parser


def namespace_package_still_found():
    root = tempfile.mkdtemp()
    os.mkdir(os.path.join(root, 'zzfsu_namespace'))
    sys.path.insert(0, root)
    try:
        spec = importlib.util.find_spec('zzfsu_namespace')
        return [spec.loader is None or type(spec.loader).__name__,
                spec.origin, len(list(spec.submodule_search_locations))]
    finally:
        sys.path.remove(root)


R = {}
R['has_a_loader'] = [without(n, lambda: has_loader(n)) for n in NAMES]
R['as_the_import_made_it'] = [raised(lambda: found_as_imported(n))
                              for n in NAMES]
R['a_meta_path_finder_answers'] = [without(n, lambda: on_meta_path(n))
                                   for n in NAMES]
R['nothing_is_imported'] = [without(n, lambda: find_leaves_it_unloaded(n))
                            for n in ('math', 'html')]
R['module_from_spec'] = [
    without('math', lambda: from_spec('math', 'sqrt')),
    without('html', lambda: from_spec('html', 'escape')),
    without('_bisect', lambda: from_spec('_bisect', 'insort_left')),
    without('_sre', lambda: from_spec('_sre', 'MAGIC'))]
R['lazy_loader'] = [
    without('math', lambda: lazy_import('math', 'sqrt')),
    without('cmath', lambda: lazy_import('cmath', 'sqrt')),
    without('html', lambda: lazy_import('html', 'escape'))]
R['submodule_of_html'] = raised(submodule_of_html)
R['namespace_package_still_found'] = raised(namespace_package_still_found)
R['unknown_name'] = raised(lambda: importlib.util.find_spec('zzfsu_missing'))

E_TRUE = [True] * 6
EXPECTED = {
    'has_a_loader': [[n, True, True, True] for n in NAMES],
    'as_the_import_made_it': [E_TRUE for n in NAMES],
    'a_meta_path_finder_answers': [True for n in NAMES],
    'nothing_is_imported': [False, False],
    'module_from_spec': [['math', True], ['html', True], ['_bisect', True],
                         ['_sre', True]],
    'lazy_loader': [['math', True, True], ['cmath', True, True],
                    ['html', True, True]],
    'submodule_of_html': ['html.parser', 'parser.py'],
    'namespace_package_still_found': [True, None, 1],
    'unknown_name': None,
}


RESULTS = {k: (R.get(k, '<missing>') == v) or 'got: %r' % (R.get(k, '<missing>'),)
           for k, v in EXPECTED.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    for k, v in RESULTS.items():
        print(('OK   ' if v is True else 'FAIL ') + k + ('' if v is True else ' ' + v))
    print('%d checks, %d failing' % (len(RESULTS), len(mismatches())))
