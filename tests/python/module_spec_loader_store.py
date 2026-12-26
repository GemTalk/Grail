"""Assigning __loader__ or __spec__ on an imported module takes effect.

An imported module holds both in dynamic instVars, which a read finds first,
and the assignment wrote the module's dictionary, so the read went on
answering the values the import set.  Every other dunder, and any module
made by types.ModuleType, took the store.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib
import importlib.abc
import importlib.util
import os
import sys
import tempfile
import types


class _Importer(importlib.abc.MetaPathFinder, importlib.abc.Loader):
    def __init__(self, name, during=None):
        self.name = name
        self.during = during

    def find_spec(self, name, path, target=None):
        if name != self.name:
            return None
        return importlib.util.spec_from_loader(name, self)

    def exec_module(self, module):
        if self.during:
            self.during(module)


def _with_meta(name, during=None):
    importer = _Importer(name, during)
    sys.meta_path.insert(0, importer)
    try:
        return importer, importlib.import_module(name)
    finally:
        sys.meta_path.remove(importer)
        sys.modules.pop(name, None)


_DIR = tempfile.mkdtemp()
with open(os.path.join(_DIR, 'grail_dunder_store_file.py'), 'w') as _f:
    _f.write('x = 1\n')
sys.path.insert(0, _DIR)


def _file_module():
    sys.modules.pop('grail_dunder_store_file', None)
    return importlib.import_module('grail_dunder_store_file')


DUNDERS = ('__loader__', '__spec__', '__file__', '__package__', '__name__',
           '__doc__')


def _stores(module):
    out = {}
    for name in DUNDERS:
        marker = object()
        setattr(module, name, marker)
        out[name] = [getattr(module, name) is marker,
                     vars(module).get(name) is marker]
    return out


def check_meta_path_module():
    return _stores(_with_meta('grail_dunder_store_meta')[1])


def check_file_module():
    return _stores(_file_module())


def check_plain_module():
    return _stores(types.ModuleType('grail_dunder_store_plain'))


def check_store_during_exec_module():
    seen = []

    def during(module):
        module.__loader__ = 'set in exec_module'
        seen.append(module.__loader__)

    importer, module = _with_meta('grail_dunder_store_exec', during)
    return [seen, module.__loader__]


def check_spec_store_then_loader_read():
    module = _file_module()
    spec = importlib.util.spec_from_loader('other', loader=None)
    module.__spec__ = spec
    return [module.__spec__ is spec, module.__spec__.name]


def check_setattr_and_object_setattr():
    module = _file_module()
    setattr(module, '__loader__', 'via setattr')
    first = module.__loader__
    object.__setattr__(module, '__loader__', 'via object')
    return [first, module.__loader__]


def _results():
    checks = {
        'meta_path_module': check_meta_path_module,
        'file_module': check_file_module,
        'plain_module': check_plain_module,
        'store_during_exec_module': check_store_during_exec_module,
        'spec_store_then_loader_read': check_spec_store_then_loader_read,
        'setattr_and_object_setattr': check_setattr_and_object_setattr,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'meta_path_module': {'__loader__': [True, True], '__spec__': [True, True], '__file__': [True, True], '__package__': [True, True], '__name__': [True, True], '__doc__': [True, True]},
    'file_module': {'__loader__': [True, True], '__spec__': [True, True], '__file__': [True, True], '__package__': [True, True], '__name__': [True, True], '__doc__': [True, True]},
    'plain_module': {'__loader__': [True, True], '__spec__': [True, True], '__file__': [True, True], '__package__': [True, True], '__name__': [True, True], '__doc__': [True, True]},
    'store_during_exec_module': [['set in exec_module'], 'set in exec_module'],
    'spec_store_then_loader_read': [True, 'other'],
    'setattr_and_object_setattr': ['via setattr', 'via object'],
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
