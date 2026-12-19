"""importlib.__import__ and importlib.util._find_spec_from_path exist.

pyclbr reads a module by ``importlib.util._find_spec_from_path(name, path)``:
a module already in sys.modules answers its own ``__spec__``, and any other
is searched for without importing its parent, ``path`` being the parent
package's ``__path__``.  test.test_importlib.util reads
``importlib.__import__``, CPython's own implementation of the builtin.
Grail's importlib had neither, so test_pyclbr could not import.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import importlib
import importlib.util
import os
import sys
import types


def call(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def spec_shape(spec):
    if spec is None:
        return None
    origin = spec.origin
    return (spec.name, os.path.basename(origin) if origin else origin,
            spec.submodule_search_locations is not None,
            callable(getattr(spec.loader, 'get_source', None)))


def _results():
    results = {}
    find = importlib.util._find_spec_from_path
    results['__import__: a module'] = call(
        lambda: importlib.__import__('os') is sys.modules['os'])
    results['__import__: fromlist'] = call(
        lambda: importlib.__import__('email.parser', fromlist=['Parser']).__name__)
    results['__import__: missing'] = call(
        lambda: importlib.__import__('no_such_module_here'))
    import email.parser
    results['imported: its own __spec__'] = call(
        lambda: find('email.parser') is sys.modules['email.parser'].__spec__)
    results['imported: a package'] = call(lambda: spec_shape(find('email')))
    # Not imported yet: searched for, and nothing is imported.
    sys.modules.pop('email.headerregistry', None)
    results['not imported: in a package'] = call(lambda: spec_shape(
        find('email.headerregistry', sys.modules['email'].__path__)))
    results['not imported: still not imported'] = 'email.headerregistry' in sys.modules
    results['not imported: no such module'] = call(
        lambda: find('email.no_such_module', sys.modules['email'].__path__))
    results['not imported: top level, no such module'] = call(
        lambda: find('no_such_module_here'))
    # A module in sys.modules answers for itself, whatever its spec.
    m = types.ModuleType('fsfp_none')
    m.__spec__ = None
    sys.modules['fsfp_none'] = m
    results['__spec__ is None'] = call(lambda: find('fsfp_none'))
    del m.__spec__
    results['__spec__ not set'] = call(lambda: find('fsfp_none'))
    sys.modules['fsfp_none'] = None
    results['sys.modules entry is None'] = call(lambda: find('fsfp_none'))
    del sys.modules['fsfp_none']
    return results


EXPECTED = {
    '__import__: a module': True,
    '__import__: fromlist': 'email.parser',
    '__import__: missing': "ModuleNotFoundError: No module named 'no_such_module_here'",
    'imported: its own __spec__': True,
    'imported: a package': ('email', '__init__.py', True, True),
    'not imported: in a package': ('email.headerregistry', 'headerregistry.py', False, True),
    'not imported: still not imported': False,
    'not imported: no such module': None,
    'not imported: top level, no such module': None,
    '__spec__ is None': 'ValueError: fsfp_none.__spec__ is None',
    '__spec__ not set': 'ValueError: fsfp_none.__spec__ is not set',
    'sys.modules entry is None': None,
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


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
