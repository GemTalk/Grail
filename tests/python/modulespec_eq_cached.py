"""importlib.machinery.ModuleSpec compares by its fields, is unhashable, and
computes ``cached`` as CPython's property does.

CPython's ModuleSpec.__eq__ compares name, loader, origin,
submodule_search_locations, cached and has_location with any object that has
them (test_spec compares a spec with a SimpleNamespace), and answers
NotImplemented when one is missing; defining __eq__ alone makes it unhashable.
``cached`` is a property: when nothing was stored, origin is set and
``_set_fileattr`` is true, it derives the bytecode path from origin and keeps
it.  ``has_location`` is ``_set_fileattr``.  Grail compared specs by identity
and its ``cached`` was always None.

The bytecode path's cache tag differs between implementations, so the checks
compare it with importlib.util.cache_from_source, as test_spec does.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import sys
import types
from importlib.machinery import ModuleSpec
from importlib.util import cache_from_source

EXPECTED = {
    'equal_specs': True,
    'equal_to_itself': True,
    'equal_to_a_namespace': True,
    'namespace_equal_to_a_spec': True,
    'equal_with_location': True,
    'unequal_name': False,
    'unequal_cached': False,
    'not_equal_operator': True,
    'incomplete_other': False,
    'incomplete_other_is_not_implemented': True,
    'a_short_circuit_skips_missing_fields': False,
    'not_equal_to_a_string': False,
    'unhashable': "unhashable type: 'ModuleSpec'",
    'cached_default': None,
    'cached_with_origin_not_location': None,
    'cached_source': True,
    'cached_set': (None, 'there'),
    'cached_source_unknown_suffix': None,
    'cached_sourceless': 'spam.pyc',
    'cached_missing_cache_tag': None,
    'cached_is_kept': True,
    'has_location_setter': (False, True, True),
    'set_fileattr_is_has_location': (True, True),
}


class _Loader:
    def __repr__(self):
        return '<Loader>'


LOADER = _Loader()
NS = types.SimpleNamespace


def _spec():
    return ModuleSpec('spam', LOADER)


def _loc_spec():
    spec = ModuleSpec('spam', LOADER, origin='spam.py')
    spec._set_fileattr = True
    return spec


def _fields(**changes):
    fields = dict(name='spam', loader=LOADER, origin=None,
                  submodule_search_locations=None, has_location=False,
                  cached=None)
    fields.update(changes)
    return NS(**fields)


def _hash():
    try:
        hash(_spec())
    except TypeError as exc:
        return str(exc)
    return 'hashable'


def _cached_set():
    spec = _spec()
    before = spec.cached
    spec.cached = 'there'
    return before, spec.cached


def _cached_after(origin):
    spec = _loc_spec()
    spec.origin = origin
    return spec.cached


def _cached_without_cache_tag():
    spec = _loc_spec()
    original = sys.implementation.cache_tag
    sys.implementation.cache_tag = None
    try:
        return spec.cached
    finally:
        sys.implementation.cache_tag = original


def _cached_is_kept():
    spec = _loc_spec()
    first = spec.cached
    spec.origin = 'other.py'
    return spec.cached == first == cache_from_source('spam.py')


def _has_location_setter():
    spec = ModuleSpec('spam', LOADER, origin='somewhere')
    before = spec.has_location
    spec.has_location = 1
    return before, spec.has_location, spec._set_fileattr


def _set_fileattr_is_has_location():
    spec = ModuleSpec('spam', LOADER, origin='spam.py')
    spec._set_fileattr = True
    return spec.has_location, spec.cached == cache_from_source('spam.py')


CHECKS = [
    ('equal_specs', lambda: _spec() == _spec()),
    ('equal_to_itself', lambda: (lambda s: s == s)(_spec())),
    ('equal_to_a_namespace', lambda: _spec() == _fields()),
    ('namespace_equal_to_a_spec', lambda: _fields() == _spec()),
    ('equal_with_location', lambda: _loc_spec() == _fields(
        origin='spam.py', has_location=True,
        cached=cache_from_source('spam.py'))),
    ('unequal_name', lambda: _spec() == _fields(name='ham')),
    ('unequal_cached', lambda: _spec() == _fields(cached='x')),
    ('not_equal_operator', lambda: _spec() != _fields(name='ham')),
    ('incomplete_other', lambda: _spec() == NS(name='spam', loader=LOADER)),
    ('incomplete_other_is_not_implemented',
     lambda: _spec().__eq__(NS(name='spam', loader=LOADER))
     is NotImplemented),
    ('a_short_circuit_skips_missing_fields',
     lambda: _spec() == NS(name='ham')),
    ('not_equal_to_a_string', lambda: _spec() == 'spam'),
    ('unhashable', _hash),
    ('cached_default', lambda: _spec().cached),
    ('cached_with_origin_not_location',
     lambda: ModuleSpec('spam', LOADER, origin='spam.py').cached),
    ('cached_source',
     lambda: _loc_spec().cached == cache_from_source('spam.py')),
    ('cached_set', _cached_set),
    ('cached_source_unknown_suffix',
     lambda: _cached_after('spam.spamspamspam')),
    ('cached_sourceless', lambda: _cached_after('spam.pyc')),
    ('cached_missing_cache_tag', _cached_without_cache_tag),
    ('cached_is_kept', _cached_is_kept),
    ('has_location_setter', _has_location_setter),
    ('set_fileattr_is_has_location', _set_fileattr_is_has_location),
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
