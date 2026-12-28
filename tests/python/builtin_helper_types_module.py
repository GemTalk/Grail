"""The __module__ of the built-in iterator, view and module types.

CPython defines the types that iter(), reversed() and a dict's keys(),
values() and items() answer, and the module type, in builtins, so each one's
__module__ is 'builtins' while its instances have none.  pickle binds several
of them as module globals (type(iter(())) and the rest), so a scan that asks
every class a module holds for its __module__, as test_pyclbr's does, reads
them all.  A class of the same name that a program defines keeps its own
module.

Grail names some of these types differently (str_iterator for CPython's
str_ascii_iterator, seq_iterator for iterator), so the checks compare
__module__ values and never the names.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import collections
import copy
import functools
import inspect
import pickle
import sys
import types


class _Seq:
    def __getitem__(self, i):
        raise IndexError(i)


def _samples():
    d = {1: 2}
    return [
        iter(()), iter([]), iter(''), iter('caf\u00e9'), iter(range(3)),
        iter(set()), iter(frozenset()), iter(d), iter(d.values()),
        iter(d.items()), d.keys(), d.values(), d.items(), reversed([]),
        reversed(range(2)), reversed(d), reversed(d.values()),
        reversed(d.items()), iter(_Seq()), iter(lambda: 1, 1), iter(b''),
        iter(bytearray()),
    ]


def _module_of(obj):
    try:
        return obj.__module__
    except AttributeError:
        return 'AttributeError'


def check_iterator_and_view_types():
    return [_module_of(type(x)) for x in _samples()]


def check_module_type():
    return [_module_of(types.ModuleType), _module_of(type(sys)),
            _module_of(type(pickle))]


def check_instances_have_no_module():
    out = []
    for x in [iter(()), iter([]), {}.keys(), {}.items(), iter(range(1)),
              iter(set())]:
        out.append(hasattr(x, '__module__'))
    return out


def check_module_scan_finds_every_class_module():
    missing = []
    for mod in [pickle, copy, types, functools, collections]:
        for name in dir(mod):
            value = getattr(mod, name)
            if isinstance(value, type) and _module_of(value) == 'AttributeError':
                missing.append(mod.__name__ + '.' + name)
    return missing


def check_same_named_classes_keep_their_module():
    class tuple_iterator:
        pass

    class dict_keys:
        pass

    class module:
        pass

    class list_iterator(object):
        pass

    return [c.__module__ == __name__
            for c in [tuple_iterator, dict_keys, module, list_iterator]]


def check_getmodule_finds_builtins():
    out = []
    for t in [type(iter(())), type({}.keys()), type(iter(range(1))),
              types.ModuleType]:
        m = inspect.getmodule(t)
        out.append(None if m is None else m.__name__)
    return out


def check_decorated_function_keeps_its_module():
    @functools.singledispatch
    def f(x):
        return x

    return [f.__module__ == __name__, f(3)]


def _results():
    checks = {
        'iterator_and_view_types': check_iterator_and_view_types,
        'module_type': check_module_type,
        'instances_have_no_module': check_instances_have_no_module,
        'module_scan_finds_every_class_module': check_module_scan_finds_every_class_module,
        'same_named_classes_keep_their_module': check_same_named_classes_keep_their_module,
        'getmodule_finds_builtins': check_getmodule_finds_builtins,
        'decorated_function_keeps_its_module': check_decorated_function_keeps_its_module,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'iterator_and_view_types': ['builtins'] * 22,
    'module_type': ['builtins', 'builtins', 'builtins'],
    'instances_have_no_module': [False, False, False, False, False, False],
    'module_scan_finds_every_class_module': [],
    'same_named_classes_keep_their_module': [True, True, True, True],
    'getmodule_finds_builtins': ['builtins', 'builtins', 'builtins', 'builtins'],
    'decorated_function_keeps_its_module': [True, 3],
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
