"""Fixture: singledispatch dispatches on the argument's __class__, as CPython does.

functools.singledispatch and singledispatchmethod looked up the argument's
Smalltalk class instead.  For a callable that is not the class type() reports,
so an implementation registered for types.FunctionType, MethodType or
BuiltinFunctionType was never found and the default ran, with no error.  The
same lookup ignored a metaclass, and an object that reports another __class__,
such as a weakref proxy or a Mock with a spec.  Modules and built-in values
were right already and must stay so.  Every check holds under CPython 3.14.
"""

import collections.abc
import enum
import functools
import math
import sys
import types
import weakref
from unittest import mock

r = {}


def generic(*classes):
    """A singledispatch function that answers the name of the class it chose."""
    dispatcher = functools.singledispatch(lambda value: 'default')
    for cls in classes:
        dispatcher.register(cls, lambda value, name=cls.__name__: name)
    return dispatcher


def module_level():
    pass


def generator_function():
    yield 1


async def coroutine_function():
    pass


def make_inner():
    captured = 1

    def inner():
        return captured
    return inner


class Plain:
    def method(self):
        pass

    @classmethod
    def for_class(cls):
        pass

    @staticmethod
    def static():
        pass


class Sub(Plain):
    pass


class Meta(type):
    pass


class WithMeta(metaclass=Meta):
    pass


class Color(enum.Enum):
    RED = 1


class ReportsInt:
    @property
    def __class__(self):
        return int


callables = generic(types.FunctionType, types.MethodType, types.BuiltinFunctionType,
                    types.MethodDescriptorType, types.WrapperDescriptorType,
                    types.MethodWrapperType)

r['a_function'] = [callables(f) for f in (
    module_level, lambda: 0, make_inner(), generator_function, coroutine_function)]
r['a_function_read_off_a_class'] = [callables(f) for f in (
    Plain.method, Plain.static, Plain().static)]
r['a_method'] = [callables(f) for f in (Plain().method, Plain.for_class, Plain().for_class)]
r['a_builtin'] = [callables(f) for f in (len, print, math.sqrt, [].append)]
r['a_descriptor'] = [callables(f) for f in (str.join, object.__str__, object().__str__)]
r['not_a_callable_type'] = [callables(v) for v in (1, 'x', None, Plain, Plain())]

r['callable_abc'] = [generic(collections.abc.Callable)(v) for v in (
    module_level, len, Plain().method, str.join, Plain, 1)]
r['a_type_outranks_an_abc'] = [generic(collections.abc.Callable, types.FunctionType)(v) for v in (
    module_level, lambda: 0, len, Plain().method)]
r['a_type_outranks_object'] = [generic(object, types.FunctionType)(v) for v in (module_level, len, 1)]

r['a_module'] = [generic(dict, types.ModuleType)(v) for v in (sys, types, types.ModuleType('m'), {})]
r['a_class'] = [generic(type, Meta, enum.EnumType)(v) for v in (Plain, int, WithMeta, Color, WithMeta())]


def reassigned():
    value = Plain()
    value.__class__ = Sub
    return value


target = Plain()
r['a_reported_class'] = [
    generic(int, ReportsInt)(ReportsInt()),
    generic(Plain)(weakref.proxy(target)),
    generic(Plain)(mock.Mock(spec=Plain)),
    generic(Plain, Sub)(reassigned())]

r['built_in_values'] = [
    generic(int, bool, float, str, bytes, list, tuple, dict, set, type(None))(v) for v in (
        1, 10 ** 40, True, 1.5, 'x', 'ሴ', b'x', [], (), {}, set(), None, 1j)]


class Methods:
    @functools.singledispatchmethod
    def kind(self, value):
        return 'default'

    @kind.register(types.FunctionType)
    def _(self, value):
        return 'function'

    @kind.register(types.BuiltinFunctionType)
    def _(self, value):
        return 'builtin'

    @kind.register(types.MethodType)
    def _(self, value):
        return 'method'

    @functools.singledispatchmethod
    @classmethod
    def class_kind(cls, value):
        return 'default'

    @class_kind.register(types.FunctionType)
    @classmethod
    def _(cls, value):
        return 'function'

    @functools.singledispatchmethod
    @staticmethod
    def static_kind(value):
        return 'default'

    @static_kind.register(types.FunctionType)
    @staticmethod
    def _(value):
        return 'function'


r['singledispatchmethod'] = [Methods().kind(v) for v in (
    module_level, lambda: 0, len, Plain().method, Plain, 1)]
r['singledispatchmethod_on_the_class'] = [
    Methods().class_kind(module_level), Methods.class_kind(module_level), Methods.class_kind(len),
    Methods().static_kind(module_level), Methods.static_kind(module_level), Methods.static_kind(len)]

EXPECTED = {
    'a_function': ['function'] * 5,
    'a_function_read_off_a_class': ['function'] * 3,
    'a_method': ['method'] * 3,
    'a_builtin': ['builtin_function_or_method'] * 4,
    'a_descriptor': ['method_descriptor', 'wrapper_descriptor', 'method-wrapper'],
    'not_a_callable_type': ['default'] * 5,
    'callable_abc': ['Callable'] * 5 + ['default'],
    'a_type_outranks_an_abc': ['function', 'function', 'Callable', 'Callable'],
    'a_type_outranks_object': ['function', 'object', 'object'],
    'a_module': ['module', 'module', 'module', 'dict'],
    'a_class': ['type', 'type', 'Meta', 'EnumType', 'default'],
    'a_reported_class': ['int', 'Plain', 'Plain', 'Sub'],
    'built_in_values': ['int', 'int', 'bool', 'float', 'str', 'str', 'bytes', 'list', 'tuple',
                        'dict', 'set', 'NoneType', 'default'],
    'singledispatchmethod': ['function', 'function', 'builtin', 'method', 'default', 'default'],
    'singledispatchmethod_on_the_class': ['function', 'function', 'default'] * 2,
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


def not_a_class():
    """Grail only: an object whose __class__ is no class dispatches on its own.

    A C extension's object reports its C type, which Grail holds as a proxy
    rather than a class.  CPython refuses this stand-in with a TypeError.
    """
    class Odd:
        @property
        def __class__(self):
            return 3
    return [generic(int)(Odd()), generic(int, Odd)(Odd())]


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-38s -> %s' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, ascii(actual)))
    print(SUMMARY)
