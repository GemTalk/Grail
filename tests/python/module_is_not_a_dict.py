"""A module object is not a dict, and is not taken for a mapping.

In Grail a module is a SymbolDictionary underneath, so a check that takes any
Smalltalk dictionary for a Python dict took every module for one:
``isinstance(sys, dict)`` was True for every module, native or source, while
``issubclass(type(sys), dict)`` was False.  Code that dispatches on
``isinstance(o, dict)`` then took the mapping path: CPython's pure-Python json
encoder called ``sys.items()`` where CPython calls ``default`` (#3066).

The same took a module for a mapping in ``dict(m)``, ``d.update(m)``,
``{**m}``, ``d | m`` and ``m | d``, which then failed on the module's refusal
of ``m[k]`` with the wrong message, and in Grail's native ``json.dumps``.  A
module's namespace (``m.__dict__``, ``globals()``, ``vars(m)``) and
``sys.modules`` are dicts and stay dicts.

An exception is recorded as its type and message.  Every expectation was
measured against CPython 3.14 with ``--emit``, and is the same whether the
file runs as ``__main__`` or is imported.
"""

import collections
import collections.abc
import json
import os
import sys
import tempfile
import types

RESULTS = {}

ROOT = os.path.realpath(tempfile.mkdtemp())
with open(os.path.join(ROOT, 'mnd_source.py'), 'w', encoding='utf-8') as _f:
    _f.write('X = 1\n\ndef f():\n    return X\n')
sys.path.insert(0, ROOT)
try:
    import mnd_source
finally:
    sys.path.remove(ROOT)

FRESH = types.ModuleType('mnd_fresh')
FRESH.a = 1


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def kinds_of_module():
    return tuple(isinstance(m, dict)
                 for m in (sys, json, os, collections, mnd_source, FRESH))


def the_module_type():
    return (issubclass(types.ModuleType, dict), issubclass(type(sys), dict),
            issubclass(type(mnd_source), dict))


def namespaces_stay_dicts():
    return (isinstance(sys.__dict__, dict), isinstance(globals(), dict),
            isinstance(vars(json), dict), isinstance(mnd_source.__dict__, dict),
            isinstance(sys.modules, dict))


def as_a_mapping():
    return (isinstance(FRESH, collections.abc.Mapping),
            isinstance(FRESH, collections.abc.MutableMapping))


def dict_of_a_module():
    return outcome(lambda: dict(FRESH))


def update_from_a_module():
    d = {}
    return outcome(lambda: d.update(FRESH)), d


def splat_a_module():
    return outcome(lambda: {**FRESH})


def merge_with_a_module():
    def ior():
        d = {}
        d |= FRESH
        return d

    def mior():
        m = FRESH
        m |= {}
        return m
    return (outcome(lambda: {} | FRESH), outcome(lambda: FRESH | {}),
            outcome(ior), outcome(mior))


def compare_with_a_dict():
    return ({} == FRESH, FRESH == {}, {} != FRESH, FRESH == FRESH)


def json_of_a_module():
    return (outcome(lambda: json.dumps(FRESH)),
            outcome(lambda: json.dumps(FRESH, default=lambda o: o.__name__)),
            outcome(lambda: json.dumps({'k': sys}, default=lambda o: o.__name__)))


def keyword_splat_of_a_module():
    def f(**kw):
        return kw
    # The message names f by its qualified name, which starts with __main__
    # or with this module's name: keep what follows it.
    got = outcome(lambda: f(**FRESH))
    return got.split('f() ', 1)[-1] if isinstance(got, str) else type(got).__name__


def match_a_module():
    match FRESH:
        case {}:
            return 'mapping'
        case _:
            return 'not a mapping'


ACTUAL = {
    'isinstance(module, dict)': kinds_of_module(),
    'module types are not dict subclasses': the_module_type(),
    'namespaces stay dicts': namespaces_stay_dicts(),
    'not a Mapping': as_a_mapping(),
    'dict(m)': dict_of_a_module(),
    'd.update(m)': update_from_a_module(),
    '{**m}': splat_a_module(),
    '| and |= with a module': merge_with_a_module(),
    '== with a dict': compare_with_a_dict(),
    'json.dumps(m)': json_of_a_module(),
    'f(**m)': keyword_splat_of_a_module(),
    'match m: case {}': match_a_module(),
}

EXPECTED = {'isinstance(module, dict)': (False, False, False, False, False, False),
           'module types are not dict subclasses': (False, False, False),
           'namespaces stay dicts': (True, True, True, True, True),
           'not a Mapping': (False, False),
           'dict(m)': "TypeError: 'module' object is not iterable",
           'd.update(m)': ("TypeError: 'module' object is not iterable", {}),
           '{**m}': "TypeError: 'module' object is not a mapping",
           '| and |= with a module': ("TypeError: unsupported operand type(s) for |: 'dict' and 'module'",
                                      "TypeError: unsupported operand type(s) for |: 'module' and 'dict'",
                                      "TypeError: 'module' object is not iterable",
                                      "TypeError: unsupported operand type(s) for |=: 'module' and 'dict'"),
           '== with a dict': (False, False, True, True),
           'json.dumps(m)': ('TypeError: Object of type module is not JSON serializable',
                             '"mnd_fresh"',
                             '{"k": "sys"}'),
           'f(**m)': 'argument after ** must be a mapping, not module',
           'match m: case {}': 'not a mapping'}


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


for _name, _got in ACTUAL.items():
    _want = EXPECTED.get(_name, '<no expectation>')
    RESULTS[_name] = (_got == _want) or ('got: ' + repr(_got)[:200] + ' want: ' + repr(_want)[:200])


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        pprint.pprint(ACTUAL, width=100, sort_dicts=False)
    else:
        for name, got in RESULTS.items():
            if got is True:
                print('OK', name)
            else:
                print('FAIL', name, got)
