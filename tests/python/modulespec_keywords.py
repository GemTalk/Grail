"""importlib.machinery.ModuleSpec takes CPython's keyword arguments.

CPython's signature is ``ModuleSpec(name, loader, *, origin=None,
loader_state=None, is_package=None)``.  Grail's ModuleSpec is a Smalltalk
class whose constructors took positional arguments only, so every call that
named origin, loader_state or is_package raised "ModuleSpec() takes no keyword
arguments": 62 of test_importlib's errors, most of test_spec's.

A true is_package gives an empty submodule_search_locations; has_location is
false for a spec built by a call (CPython sets it from spec_from_file_location,
not from origin); and a bad call is refused as CPython's __init__ refuses it.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import sys
from importlib.machinery import ModuleSpec

EXPECTED = {
    'positional_only': ('a.b', True, None, None, None, 'a', False, None),
    'origin_keyword': ('a.b', True, '/x/b.py', None, None, 'a', False, None),
    'is_package_true': ('a.b', True, None, None, [], 'a.b', False, None),
    'is_package_false': ('a.b', True, None, None, None, 'a', False, None),
    'loader_state': ('a', True, None, {'k': 1}, None, '', False, None),
    'every_keyword': ('pkg', True, 'o', 7, [], 'pkg', False, None),
    'name_and_loader_by_keyword':
        ('m', True, None, None, None, '', False, None),
    'loader_by_keyword': ('m', False, None, None, None, '', False, None),
    'is_an_instance': True,
    'repr': "ModuleSpec(name='m', loader=<Loader>, origin='o')",
    'repr_of_a_package':
        "ModuleSpec(name='p', loader=None, submodule_search_locations=[])",
    'repr_of_a_name_with_a_quote': 'ModuleSpec(name="it\'s", loader=None)',
    'unexpected_keyword':
        "ModuleSpec.__init__() got an unexpected keyword argument 'bogus'",
    'multiple_values':
        "ModuleSpec.__init__() got multiple values for argument 'name'",
    'too_many_positionals':
        'ModuleSpec.__init__() takes 3 positional arguments but 4 positional arguments (and 1 keyword-only argument) were given',
    'missing_loader':
        "ModuleSpec.__init__() missing 1 required positional argument: 'loader'",
    'missing_both':
        "ModuleSpec.__init__() missing 2 required positional arguments: 'name' and 'loader'",
}


class _Loader:
    def __repr__(self):
        return '<Loader>'


LOADER = _Loader()


def _fields(spec):
    return (spec.name, spec.loader is LOADER, spec.origin, spec.loader_state,
            spec.submodule_search_locations, spec.parent, spec.has_location,
            spec.cached)


def _refusal(*args, **kwargs):
    try:
        ModuleSpec(*args, **kwargs)
    except TypeError as exc:
        return str(exc)
    return 'no TypeError'


CHECKS = [
    ('positional_only', lambda: _fields(ModuleSpec('a.b', LOADER))),
    ('origin_keyword', lambda: _fields(ModuleSpec('a.b', LOADER, origin='/x/b.py'))),
    ('is_package_true', lambda: _fields(ModuleSpec('a.b', LOADER, is_package=True))),
    ('is_package_false', lambda: _fields(ModuleSpec('a.b', LOADER, is_package=False))),
    ('loader_state', lambda: _fields(ModuleSpec('a', LOADER, loader_state={'k': 1}))),
    ('every_keyword', lambda: _fields(ModuleSpec(
        'pkg', LOADER, origin='o', loader_state=7, is_package=True))),
    ('name_and_loader_by_keyword',
     lambda: _fields(ModuleSpec(name='m', loader=LOADER))),
    ('loader_by_keyword', lambda: _fields(ModuleSpec('m', loader=None))),
    ('is_an_instance', lambda: isinstance(
        ModuleSpec('m', None, origin='o'), ModuleSpec)),
    ('repr', lambda: repr(ModuleSpec('m', LOADER, origin='o'))),
    ('repr_of_a_package',
     lambda: repr(ModuleSpec('p', None, is_package=True))),
    ('repr_of_a_name_with_a_quote', lambda: repr(ModuleSpec("it's", None))),
    ('unexpected_keyword', lambda: _refusal('a', None, bogus=1)),
    ('multiple_values', lambda: _refusal('a', None, name='b')),
    ('too_many_positionals', lambda: _refusal('a', None, 'o', origin='x')),
    ('missing_loader', lambda: _refusal('a', origin='x')),
    ('missing_both', lambda: _refusal(origin='x')),
]


def _results():
    out = {}
    for key, check in CHECKS:
        try:
            out[key] = check()
        except BaseException as exc:
            out[key] = 'raised %s: %s' % (type(exc).__name__, exc)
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
