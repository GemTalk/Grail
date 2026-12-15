"""Fixture: ``types`` has ``__all__`` and ``CapsuleType``, and datetime's C API
capsule is one.

Grail's types module had no ``__all__`` and no ``CapsuleType``, and
``_datetime`` had no ``datetime_CAPI``. In CPython 3.14, types.py takes every
type from the C module ``_types``, and ``CapsuleType`` is the one type its
pure-Python fallback cannot define. Grail now has a ``_types`` module that holds
``CapsuleType``, the type of capsules, and types.py imports it from there.
``_datetime.datetime_CAPI`` is a capsule of that type.

Every EXPECTED value is what CPython 3.14 prints (``--emit``).
"""

import copy
import pickle
import re
import sys
import types

r = {}


def _try(thunk):
    try:
        return ('ok', thunk())
    except BaseException as e:
        return (type(e).__name__, str(e))


def _addressless(text):
    return re.sub(r'0x[0-9a-fA-F]+', '0xADDR', text)


def _star_import():
    namespace = {}
    exec('from types import *', namespace)
    return sorted(n for n in namespace if n != '__builtins__')


def _class_statement():
    class Capsule(types.CapsuleType):
        pass
    return Capsule.__name__


def _capi():
    import _datetime
    return _datetime.datetime_CAPI


def _pure_types():
    from test.support.import_helper import import_fresh_module
    pure = import_fresh_module('types', blocked=['_types'])
    return ('CapsuleType' in pure.__all__, hasattr(pure, 'CapsuleType'))


CapsuleType = types.CapsuleType

r['types.__all__'] = _try(lambda: sorted(types.__all__))
r['from types import * binds __all__'] = _try(
    lambda: _star_import() == sorted(types.__all__))
r['CapsuleType is in __all__'] = _try(lambda: 'CapsuleType' in types.__all__)
r['the names CapsuleType reports'] = _try(lambda: (
    CapsuleType.__name__, CapsuleType.__qualname__, CapsuleType.__module__))
r['_types holds the same CapsuleType'] = _try(
    lambda: __import__('_types').CapsuleType is CapsuleType)
r['its bases'] = _try(lambda: [b.__name__ for b in CapsuleType.__bases__])
r['its doc'] = _try(lambda: CapsuleType.__doc__)
r['calling it'] = _try(lambda: CapsuleType())
r['calling it with an argument'] = _try(lambda: CapsuleType('name'))
r['subclassing it with type()'] = _try(
    lambda: type('Capsule', (CapsuleType,), {}).__name__)
r['subclassing it with a class statement'] = _try(_class_statement)
r['datetime_CAPI is a capsule'] = _try(
    lambda: isinstance(_capi(), CapsuleType))
r['datetime_CAPI is listed by dir()'] = _try(
    lambda: 'datetime_CAPI' in dir(sys.modules['_datetime']))
r['its repr'] = _try(lambda: _addressless(repr(_capi())))
r['its public attributes'] = _try(
    lambda: [n for n in dir(_capi()) if not n.startswith('_')])
r['setting an attribute on it'] = _try(lambda: setattr(_capi(), 'x', 1))
r['reading a missing attribute'] = _try(lambda: _capi().x)
r['it has no __dict__'] = _try(lambda: hasattr(_capi(), '__dict__'))
r['hash and equality are identity'] = _try(lambda: (
    hash(_capi()) == hash(_capi()), _capi() == _capi(), _capi() != _capi(),
    _capi() == object()))
r['it is true'] = _try(lambda: bool(_capi()))
r['copy.copy refuses it'] = _try(lambda: copy.copy(_capi()))
r['copy.deepcopy refuses it'] = _try(lambda: copy.deepcopy(_capi()))
r['pickle refuses it, at every protocol'] = _try(lambda: [
    _try(lambda: pickle.dumps(_capi(), protocol))
    for protocol in range(pickle.HIGHEST_PROTOCOL + 1)])
r['object.__new__(CapsuleType)'] = _try(
    lambda: _addressless(repr(object.__new__(CapsuleType))))
r['the pure-Python types module'] = _try(_pure_types)


EXPECTED = {
    'types.__all__': ('ok', ['AsyncGeneratorType', 'BuiltinFunctionType', 'BuiltinMethodType', 'CapsuleType', 'CellType', 'ClassMethodDescriptorType', 'CodeType', 'CoroutineType', 'DynamicClassAttribute', 'EllipsisType', 'FrameType', 'FunctionType', 'GeneratorType', 'GenericAlias', 'GetSetDescriptorType', 'LambdaType', 'MappingProxyType', 'MemberDescriptorType', 'MethodDescriptorType', 'MethodType', 'MethodWrapperType', 'ModuleType', 'NoneType', 'NotImplementedType', 'SimpleNamespace', 'TracebackType', 'UnionType', 'WrapperDescriptorType', 'coroutine', 'get_original_bases', 'new_class', 'prepare_class', 'resolve_bases']),
    'from types import * binds __all__': ('ok', True),
    'CapsuleType is in __all__': ('ok', True),
    'the names CapsuleType reports': ('ok', ('PyCapsule', 'PyCapsule', 'builtins')),
    '_types holds the same CapsuleType': ('ok', True),
    'its bases': ('ok', ['object']),
    'its doc': ('ok', 'Capsule objects let you wrap a C "void *" pointer in a Python\nobject.  They\'re a way of passing data through the Python interpreter\nwithout creating your own custom type.\n\nCapsules are used for communication between extension modules.\nThey provide a way for an extension module to export a C interface\nto other extension modules, so that extension modules can use the\nPython import mechanism to link to one another.\n'),
    'calling it': ('TypeError', "cannot create 'PyCapsule' instances"),
    'calling it with an argument': ('TypeError', "cannot create 'PyCapsule' instances"),
    'subclassing it with type()': ('TypeError', "type 'PyCapsule' is not an acceptable base type"),
    'subclassing it with a class statement': ('TypeError', "type 'PyCapsule' is not an acceptable base type"),
    'datetime_CAPI is a capsule': ('ok', True),
    'datetime_CAPI is listed by dir()': ('ok', True),
    'its repr': ('ok', '<capsule object "datetime.datetime_CAPI" at 0xADDR>'),
    'its public attributes': ('ok', []),
    'setting an attribute on it': ('AttributeError', "'PyCapsule' object has no attribute 'x' and no __dict__ for setting new attributes"),
    'reading a missing attribute': ('AttributeError', "'PyCapsule' object has no attribute 'x'"),
    'it has no __dict__': ('ok', False),
    'hash and equality are identity': ('ok', (True, True, False, False)),
    'it is true': ('ok', True),
    'copy.copy refuses it': ('TypeError', "cannot pickle 'PyCapsule' object"),
    'copy.deepcopy refuses it': ('TypeError', "cannot pickle 'PyCapsule' object"),
    'pickle refuses it, at every protocol': ('ok', [('TypeError', "cannot pickle 'PyCapsule' object"), ('TypeError', "cannot pickle 'PyCapsule' object"), ('TypeError', "cannot pickle 'PyCapsule' object"), ('TypeError', "cannot pickle 'PyCapsule' object"), ('TypeError', "cannot pickle 'PyCapsule' object"), ('TypeError', "cannot pickle 'PyCapsule' object")]),
}

KNOWN_DIVERGENCES = {
    # CPython: 'object.__new__(CapsuleType)': ('TypeError', "cannot create 'PyCapsule' instances"),
    # CapsuleType's __new__ refuses every caller, as CPython's missing tp_new
    # does, but Grail's object.__new__ still builds an instance (with no name,
    # so it reads as a NULL capsule). _types._capsule relies on that.
    'object.__new__(CapsuleType)': ('ok', '<capsule object NULL at 0xADDR>'),
    # CPython: 'the pure-Python types module': ('ok', (False, False)),
    # Grail's import_fresh_module returns the ordinary types module for
    # blocked=['_types'], so the "pure-Python" copy has CapsuleType too. A
    # genuine copy would rerun types.py and make new classes for the types
    # Grail writes in Python, where CPython's fallback derives the same
    # objects. test_types' test_names stays skipped for this reason.
    'the pure-Python types module': ('ok', (True, True)),
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
# What the SUnit peer asserts for the divergences: Grail still answers them.
DIVERGING = '%d of %d diverging as Grail diverges' % (
    sum(r.get(k) == v for k, v in KNOWN_DIVERGENCES.items()),
    len(KNOWN_DIVERGENCES))
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS,
    sorted(r) == sorted(list(EXPECTED) + list(KNOWN_DIVERGENCES)))


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for key, value in r.items():
            print('    %r: %r,' % (key, value))
        raise SystemExit
    for key in EXPECTED:
        actual = r[key]
        ok = actual == EXPECTED[key]
        print('%-5s %-45s -> %s' % ('OK' if ok else 'FAIL', key,
                                    'as expected' if ok else repr(actual)))
    for key, expected in KNOWN_DIVERGENCES.items():
        actual = r[key]
        print('%-5s %-45s -> %r' % ('OK' if actual == expected else 'XFAIL',
                                    key, actual))
    print(SUMMARY)
