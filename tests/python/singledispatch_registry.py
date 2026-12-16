"""Fixture: a singledispatch function's ``registry`` is the one CPython makes.

CPython registers the default for ``object`` and publishes the dict as a read-only
mappingproxy.  Grail's had no entry for the default, listed the others in no
particular order, and was the dictionary itself, so ``g.registry.clear()`` removed
every implementation.  Every check holds under CPython 3.14.
"""

import collections.abc
import functools
import types
from functools import singledispatch

r = {}


def default(value):
    return 'default'


def answer(tag):
    return lambda value: tag


def names(classes):
    return [each.__name__ for each in classes]


def error(function, *args):
    try:
        return function(*args)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


g = singledispatch(default)
registry = g.registry
r['a_new_function'] = [names(registry), registry[object] is default, g.dispatch(object) is default]
r['a_read_only_view'] = [type(registry) is types.MappingProxyType, g.registry is registry]

implementations = {object: default}
for cls in (str, int, float, list, collections.abc.Sized, type(None), bool, type):
    implementations[cls] = g.register(cls, answer(cls.__name__))

# The view made before they were registered shows them, in that order.
r['in_order_of_registration'] = [
    names(registry), names(registry.keys()), len(registry), registry == implementations,
    all(registry[cls] is implementation for cls, implementation in registry.items())]
r['lookups'] = [int in registry, object in registry, complex in registry,
                registry.get(complex), error(lambda: registry[complex])]


def set_item():
    registry[complex] = default


def delete_item():
    del registry[int]


r['refuses_a_change'] = [error(set_item), error(delete_item)] + [
    hasattr(registry, each) for each in ('clear', 'pop', 'update', 'setdefault', 'popitem')]

copied = registry.copy()
copied.clear()
r['a_copy_is_separate'] = [type(copied) is dict, len(registry), g(1)]

r['dispatch_agrees_with_it'] = [
    [cls.__name__ for cls in implementations if g.dispatch(cls) is not registry[cls]],
    g.dispatch(complex) is registry[object], g.dispatch(set) is registry[collections.abc.Sized]]

g.register(int, answer('int again'))
r['registering_again'] = [names(registry)[:4], g(1), g(True), registry[int](1)]

# The default is an entry like any other.
g.register(object, answer('new default'))
r['a_new_default'] = [g(1j), g.dispatch(object)(1), registry[object](1), names(registry)[0],
                      g.__wrapped__ is default, g(1)]

# An attribute of the same name is only an attribute.
h = singledispatch(default)
h.register(int, answer('int'))
h.default = h.dispatchCache = 'mine'
r['attributes_do_not_reach_it'] = [h(1), h(1j), h.default, h.dispatchCache]
h.registry = {}
r['not_even_registry'] = [h(1), h(1j), h.registry]

r['clear_cache'] = [h._clear_cache(), h(1)]


# One made by another singledispatch function, and what functools.wraps copies.
@functools.wraps(g)
def wrapper(value):
    return g(value)


nested = singledispatch(h)
nested.register(str, answer('str'))
r['nested_and_wrapped'] = [nested(1), nested('s'), nested(1j), wrapper.registry is registry]


@singledispatch
def union(value):
    return 'default'


@union.register
def _(value: int | str | None):
    return 'union'


r['a_union'] = names(union.registry)


class Methods:
    @functools.singledispatchmethod
    def m(self, value):
        return 'default'

    @m.register(int)
    def _(self, value):
        return 'int'


dispatcher = Methods.__dict__['m'].dispatcher
r['a_method'] = [names(dispatcher.registry), dispatcher.registry[object].__name__,
                 dispatcher.registry[object] is Methods.__dict__['m'].func]

r['find_impl'] = [
    functools._find_impl(bool, {int: 1, object: 2}), functools._find_impl(str, {int: 1, object: 2}),
    functools._find_impl(str, {int: 1}), functools._find_impl(complex, union.registry).__name__]


# Two ABCs that are equally specific: the message names the first registered first.
class Both:
    def __len__(self):
        return 0

    def __iter__(self):
        return iter(())


def ambiguous(*classes):
    function = singledispatch(default)
    for each in classes:
        function.register(each, answer(each.__name__))
    return error(function, Both())


r['ambiguous'] = [ambiguous(collections.abc.Sized, collections.abc.Iterable),
                  ambiguous(collections.abc.Iterable, collections.abc.Sized)]


ORDER = ['object', 'str', 'int', 'float', 'list', 'Sized', 'NoneType', 'bool', 'type']
EXPECTED = {
    'a_new_function': [['object'], True, True],
    'a_read_only_view': [True, True],
    'in_order_of_registration': [ORDER, ORDER, 9, True, True],
    'lookups': [True, True, False, None, "KeyError: <class 'complex'>"],
    'refuses_a_change': [
        "TypeError: 'mappingproxy' object does not support item assignment",
        "TypeError: 'mappingproxy' object does not support item deletion"] + [False] * 5,
    'a_copy_is_separate': [True, 9, 'int'],
    'dispatch_agrees_with_it': [[], True, True],
    'registering_again': [ORDER[:4], 'int again', 'bool', 'int again'],
    'a_new_default': ['new default', 'new default', 'new default', 'object', True, 'int again'],
    'attributes_do_not_reach_it': ['int', 'default', 'mine', 'mine'],
    'not_even_registry': ['int', 'default', {}],
    'clear_cache': [None, 'int'],
    'nested_and_wrapped': ['int', 'str', 'default', True],
    'a_union': ['object', 'int', 'str', 'NoneType'],
    'a_method': [['object', 'int'], 'm', True],
    'find_impl': [1, 2, None, 'union'],
    'ambiguous': [
        'RuntimeError: Ambiguous dispatch: %s or %s' % (first, second)
        for one, other in [("<class 'collections.abc.Sized'>", "<class 'collections.abc.Iterable'>")]
        for first, second in ((one, other), (other, one))],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-30s -> %s' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, ascii(actual)))
    print(SUMMARY)
