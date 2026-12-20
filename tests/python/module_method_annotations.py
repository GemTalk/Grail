"""Fixture: a module's own annotations and its classes' method annotations.

A module's annotations are stored by its body (PEP 649's ``__annotate__``, or
PEP 563's ``__annotations__`` dict), and a class's method annotations are kept
in a per-class table the method's ``__annotate__`` reads.  On Grail's IR arm
both are built through IR rather than compiled from text; this fixture holds
them to CPython's answers: annotations naming later names, a module with no
statement but an annotation, methods of every kind (classmethods,
staticmethods, properties, a decorated method and a method-local class's), and
``__annotate__`` called with each format.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import annotationlib
import importlib
import inspect
import os
import sys
import typing

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

VALUE, VALUE_WITH_FAKE_GLOBALS, FORWARDREF, STRING = 1, 2, 3, 4


def fresh(name):
    sys.modules.pop('pkg_module_method_annotations.' + name, None)
    return importlib.import_module('pkg_module_method_annotations.' + name)


def outcome(call):
    try:
        return call()
    except Exception as e:
        return type(e).__name__


def names(d):
    return {k: (v.__name__ if isinstance(v, type) else repr(v)) for k, v in d.items()}


def formats(fn):
    return [outcome(lambda f=f: names(fn(f))) for f in (VALUE, VALUE_WITH_FAKE_GLOBALS, FORWARDREF, STRING)]


def _results():
    r = {}
    m = fresh('pep649')
    r['649 module __annotate__ before read'] = ['__annotations__' in vars(m), callable(m.__annotate__)]
    r['649 module annotations'] = names(m.__annotations__)
    r['649 module formats'] = formats(m.__annotate__)
    r['649 module get_annotations STRING'] = inspect.get_annotations(m, format=annotationlib.Format.STRING)
    r['649 module get_type_hints'] = names(typing.get_type_hints(m))
    L = m.Later
    r['649 plain'] = names(L.plain.__annotations__)
    r['649 plain formats'] = formats(L.plain.__annotate__)
    r['649 classmethod'] = names(L.make.__annotations__)
    r['649 classmethod via instance'] = names(L().make.__annotations__)
    r['649 staticmethod'] = names(L.static.__annotations__)
    r['649 property getter'] = names(L.prop.fget.__annotations__)
    r['649 property setter'] = names(L.prop.fset.__annotations__)
    r['649 cached method'] = names(L.cached.__wrapped__.__annotations__)
    r['649 bound method'] = names(L().plain.__annotations__)
    r['649 get_type_hints method'] = names(typing.get_type_hints(L.plain))
    r['649 signature'] = str(inspect.signature(L.plain))
    Inner = L().holder(5)
    r['649 method-local class'] = names(Inner.m.__annotations__)
    r['649 method-local class formats'] = formats(Inner.m.__annotate__)
    r['649 annotate is fresh per read'] = L.plain.__annotations__ is L.plain.__annotations__

    m = fresh('pep563')
    r['563 module annotations'] = m.__annotations__
    r['563 module __annotate__'] = m.__dict__.get('__annotate__', 'absent')
    r['563 plain'] = L2 = m.Later.plain.__annotations__
    r['563 classmethod'] = m.Later.make.__annotations__
    r['563 staticmethod'] = m.Later.static.__annotations__
    r['563 property'] = m.Later.prop.fget.__annotations__
    r['563 method-local class'] = m.Later().holder().m.__annotations__
    r['563 get_type_hints'] = names(typing.get_type_hints(m.Later.make))

    m = fresh('only')
    r['only: annotations'] = names(m.__annotations__)
    r['only: formats'] = formats(m.__annotate__)
    r['only: no global x'] = 'x' in vars(m)
    m = fresh('only563')
    r['only563: annotations'] = m.__annotations__

    m = fresh('raising')
    r['raising: import ok'] = m.ok
    r['raising: module VALUE'] = outcome(lambda: m.__annotations__)
    r['raising: module FORWARDREF'] = outcome(lambda: sorted(
        annotationlib.get_annotations(m, format=annotationlib.Format.FORWARDREF)))
    r['raising: module STRING'] = annotationlib.get_annotations(m, format=annotationlib.Format.STRING)
    r['raising: method VALUE'] = outcome(lambda: m.C.m.__annotations__)
    r['raising: method STRING'] = annotationlib.get_annotations(m.C.m, format=annotationlib.Format.STRING)
    return r


EXPECTED = {
    '649 module __annotate__ before read': [False, True],
    '649 module annotations': {'a': 'int', 'b': 'Later', 'c': 'list[pkg_module_method_annotations.pep649.Later]',
                               'd': "'str'"},
    '649 module formats': [{'a': 'int', 'b': 'Later', 'c': 'list[pkg_module_method_annotations.pep649.Later]',
                            'd': "'str'"},
                           {'a': 'int', 'b': 'Later', 'c': 'list[pkg_module_method_annotations.pep649.Later]',
                            'd': "'str'"},
                           'NotImplementedError', 'NotImplementedError'],
    '649 module get_annotations STRING': {'a': 'int', 'b': 'Later', 'c': 'list[Later]', 'd': 'str'},
    '649 module get_type_hints': {'a': 'int', 'b': 'Later', 'c': 'list[pkg_module_method_annotations.pep649.Later]',
                                  'd': 'str'},
    '649 plain': {'x': 'int', 'rest': 'str', 'flag': 'bool', 'kw': 'float', 'return': "'Later'"},
    '649 plain formats': [{'x': 'int', 'rest': 'str', 'flag': 'bool', 'kw': 'float', 'return': "'Later'"},
                          {'x': 'int', 'rest': 'str', 'flag': 'bool', 'kw': 'float', 'return': "'Later'"},
                          'NotImplementedError', 'NotImplementedError'],
    '649 classmethod': {'n': 'Later', 'return': 'Later'},
    '649 classmethod via instance': {'n': 'Later', 'return': 'Later'},
    '649 staticmethod': {'s': 'str', 'return': 'int'},
    '649 property getter': {'return': 'int'},
    '649 property setter': {'v': 'int', 'return': 'None'},
    '649 cached method': {'k': 'int', 'return': 'Later'},
    '649 bound method': {'x': 'int', 'rest': 'str', 'flag': 'bool', 'kw': 'float', 'return': "'Later'"},
    '649 get_type_hints method': {'x': 'int', 'rest': 'str', 'flag': 'bool', 'kw': 'float', 'return': 'Later'},
    '649 signature': "(self, x: int, *rest: str, flag: bool = False, **kw: float) -> 'Later'",
    '649 method-local class': {'y': 'Later', 'w': 'int', 'return': 'Inner'},
    '649 method-local class formats': [{'y': 'Later', 'w': 'int', 'return': 'Inner'},
                                       {'y': 'Later', 'w': 'int', 'return': 'Inner'},
                                       'NotImplementedError', 'NotImplementedError'],
    '649 annotate is fresh per read': True,
    '563 module annotations': {'a': 'int', 'b': 'Later', 'c': 'list[Later]'},
    '563 module __annotate__': 'absent',
    '563 plain': {'x': 'int', 'rest': 'str', 'kw': 'float', 'return': 'Later'},
    '563 classmethod': {'n': 'Later', 'return': 'Later'},
    '563 staticmethod': {'s': 'str', 'return': 'int'},
    '563 property': {'return': 'Alias'},
    '563 method-local class': {'y': 'Later', 'return': 'Inner'},
    '563 get_type_hints': {'n': 'Later', 'return': 'Later'},
    'only: annotations': {'x': 'int'},
    'only: formats': [{'x': 'int'}, {'x': 'int'}, 'NotImplementedError', 'NotImplementedError'],
    'only: no global x': False,
    'only563: annotations': {'x': 'Undefined'},
    'raising: import ok': 1,
    'raising: module VALUE': 'NameError',
    'raising: module FORWARDREF': ['bad', 'ok'],
    'raising: module STRING': {'ok': 'int', 'bad': 'undefined_name'},
    'raising: method VALUE': 'NameError',
    'raising: method STRING': {'p': 'also_undefined', 'return': 'int'},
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
