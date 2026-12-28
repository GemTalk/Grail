"""A module's namespace answers what its attributes answer, and leaves them.

``vars(m)``, ``m.__dict__`` and ``m.x`` are two views of one namespace in
CPython.  Grail resolves a module written in Smalltalk (math, os, datetime,
...) through two lookups, which kept rules of their own for its methods: the
namespace read wrapped values such as math.pi and os.environ as functions and
cached the wrapper where the attribute read looks first, so one ``vars(os)``
left os.environ a function for the rest of the session.  These checks read
values both ways, in both orders, walk whole namespaces, and check that a
function filed among values (struct._clearcache) reads as a function.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import cmath
import datetime
import fractions
import functools
import io
import math
import numbers
import os
import struct
import sys
import warnings
import zlib

_VALUES = [
    (math, 'pi'), (math, 'inf'), (math, 'tau'), (cmath, 'pi'), (cmath, 'infj'),
    (datetime, 'date'), (datetime, 'MAXYEAR'), (datetime, 'UTC'),
    (functools, 'WRAPPER_ASSIGNMENTS'), (functools, 'WRAPPER_UPDATES'),
    (os, 'sep'), (os, 'linesep'), (os, 'pathsep'), (io, 'IOBase'),
    (io, 'RawIOBase'), (numbers, 'Number'), (numbers, 'Integral'),
    (fractions, 'Fraction'), (zlib, 'ZLIB_VERSION'),
]


def _type_name(v):
    return type(v).__name__


def check_dict_read_then_attribute():
    out = []
    for mod, name in _VALUES:
        via_dict = mod.__dict__[name]
        out.append([_type_name(via_dict), _type_name(getattr(mod, name)),
                    via_dict is getattr(mod, name) or via_dict == getattr(mod, name)])
    return out


def check_vars_read_keeps_value():
    out = []
    for mod, name in _VALUES:
        before = getattr(mod, name)
        via_vars = vars(mod)[name]
        after = getattr(mod, name)
        out.append([_type_name(before), _type_name(via_vars), _type_name(after)])
    return out


def check_values_through_the_namespace():
    return [vars(math)['pi'], math.__dict__['tau'] == math.tau,
            vars(os)['sep'], vars(datetime)['MAXYEAR'],
            vars(datetime)['date'] is datetime.date,
            vars(numbers)['Number'] is numbers.Number]


def check_environ_survives_a_namespace_walk():
    d = dict(vars(os))
    items = [k for k, v in vars(os).items() if k == 'environ']
    return [_type_name(d['environ']), _type_name(os.environ), items,
            os.environ.get('GRAIL_NO_SUCH_VARIABLE_FOR_THIS_CHECK', 'absent'),
            isinstance(os.environ, type(d['environ']))]


def _read(read):
    try:
        return _type_name(read())
    except (AttributeError, KeyError):
        return None


def check_namespace_agrees_with_attributes():
    # A name that EVERY read refuses is skipped: Grail's dir() also lists the
    # first keyword of a module's multi-keyword Smalltalk helpers (#3435),
    # which no read answers.  CPython lists no such name, so it skips none.
    mismatched = []
    for mod in [math, cmath, os, functools, zlib, struct, datetime, numbers,
                io, fractions]:
        names = [n for n in dir(mod) if n in vars(mod)]
        by_attr = {n: _read(lambda: getattr(mod, n)) for n in names}
        by_dict = {n: _read(lambda: vars(mod)[n]) for n in names}
        again = {n: _read(lambda: getattr(mod, n)) for n in names}
        for n in names:
            if by_attr[n] is by_dict[n] is again[n] is None:
                continue
            if not (by_attr[n] == by_dict[n] == again[n]):
                mismatched.append([mod.__name__, n, by_attr[n], by_dict[n], again[n]])
    return mismatched


def check_clearcache_is_a_function():
    from struct import _clearcache
    return [callable(struct._clearcache), callable(_clearcache),
            callable(vars(struct)['_clearcache']), struct._clearcache()]


def check_warnings_still_record_after_a_walk():
    d = dict(vars(warnings))
    with warnings.catch_warnings(record=True) as w:
        warnings.simplefilter('always')
        warnings.warn('first', UserWarning)
        warnings.warn('second', RuntimeWarning)
    return ['filters' in d, [str(x.message) for x in w],
            [x.category.__name__ for x in w]]


def _results():
    # clearcache first: a namespace walk over struct caches whatever it read
    # for _clearcache in the slot the attribute read checks first, so after
    # one the check would read that, not the attribute read's own answer.
    checks = {
        'clearcache_is_a_function': check_clearcache_is_a_function,
        'dict_read_then_attribute': check_dict_read_then_attribute,
        'vars_read_keeps_value': check_vars_read_keeps_value,
        'values_through_the_namespace': check_values_through_the_namespace,
        'environ_survives_a_namespace_walk': check_environ_survives_a_namespace_walk,
        'namespace_agrees_with_attributes': check_namespace_agrees_with_attributes,
        'warnings_still_record_after_a_walk': check_warnings_still_record_after_a_walk,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


_TYPES = ['float', 'float', 'float', 'float', 'complex', 'type', 'int', 'timezone', 'tuple', 'tuple', 'str', 'str', 'str', 'ABCMeta', 'ABCMeta', 'ABCMeta', 'ABCMeta', 'ABCMeta', 'str']

EXPECTED = {
    'clearcache_is_a_function': [True, True, True, None],
    'dict_read_then_attribute': [[t, t, True] for t in _TYPES],
    'vars_read_keeps_value': [[t, t, t] for t in _TYPES],
    'values_through_the_namespace': [3.141592653589793, True, '/', 9999, True, True],
    'environ_survives_a_namespace_walk': ['_Environ', '_Environ', ['environ'], 'absent', True],
    'namespace_agrees_with_attributes': [],
    'warnings_still_record_after_a_walk': [True, ['first', 'second'], ['UserWarning', 'RuntimeWarning']],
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
