"""A store reaches a data descriptor that a class gets through a base merged
into one of its bases.

Grail roots a class with several bases at one of them and copies the others
in.  ``class M(A, P)`` with A and P of equal depth is rooted at A, and P's
class attributes are copied into M.  ``class Y(Mixin, M)`` is rooted at Mixin,
and M's own are copied into Y -- but not P's, which M only holds as copies.
A read of ``y.x`` walks the MRO and found P's ``x = property(...)``; a store
asked only the superclass chain, missed it, and wrote an instance attribute
beside it.  The property's setter never ran and reads went on answering the
getter's old value.

mock's AsyncMock is that shape: ``class AsyncMock(AsyncMockMixin,
AsyncMagicMixin, Mock)``, rooted at AsyncMagicMixin, with
``side_effect = property(...)`` defined by NonCallableMock and merged into
Mock.  ``AsyncMock(side_effect=f)`` lost f, and awaiting the mock answered a
child mock instead of calling it (test_unittest.testmock.testasync).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import asyncio
import sys


class Base:
    pass


class A(Base):
    def a(self):
        return 'a'


class Getset:
    """A data descriptor of the user's own."""

    def __get__(self, obj, owner=None):
        if obj is None:
            return self
        return obj.__dict__.get('_g', 'unset')

    def __set__(self, obj, value):
        obj.__dict__['_g'] = ('set', value)

    def __delete__(self, obj):
        obj.__dict__['_g'] = 'deleted'


class GetOnly:
    """A non-data descriptor: an instance store shadows it."""

    def __get__(self, obj, owner=None):
        return 'from GetOnly'


class P(Base):
    def _get_x(self):
        return self.__dict__.get('_x', 'unset')

    def _set_x(self, v):
        self.__dict__['_x'] = v

    def _del_x(self):
        self.__dict__['_x'] = 'deleted'

    x = property(_get_x, _set_x, _del_x)
    ro = property(lambda self: 'read-only')
    g = Getset()
    n = GetOnly()


class M(A, P):          # P is copied into M
    pass


class X0(Base):
    pass


class Mixin(X0):         # as deep as M, and first: the class is rooted here
    pass


class Y(Mixin, M):
    pass


class Plain(X0):
    x = 'plain'          # nearer than P in Y2's MRO


class Y2(Plain, M):
    pass


class Q(Base):
    def x(self):         # a def nearer than P in Y3's MRO
        return 'def'


class Y3(Mixin, Q, M):
    pass


def check_store_reaches_the_setter():
    o = Y()
    o.x = 5
    return [o.x, o.__dict__.get('_x'), 'x' in o.__dict__]


def check_object_setattr_reaches_the_setter():
    o = Y()
    object.__setattr__(o, 'x', 6)
    return [o.x, 'x' in o.__dict__]


def check_type_built_class():
    T = type('T', (Mixin, M), {})
    o = T()
    o.x = 7
    return [o.x, 'x' in o.__dict__]


def check_delete_reaches_the_deleter():
    o = Y()
    o.x = 1
    del o.x
    return [o.x, 'x' in o.__dict__]


def check_user_data_descriptor():
    o = Y()
    o.g = 2
    first = o.g
    del o.g
    return [first, o.g, 'g' in o.__dict__]


def check_read_only_property_refuses():
    o = Y()
    try:
        o.ro = 3
    except AttributeError as e:
        return ['AttributeError', str(e), 'ro' in o.__dict__]
    return ['stored', o.ro, 'ro' in o.__dict__]


def check_non_data_descriptor_is_shadowed():
    o = Y()
    before = o.n
    o.n = 4
    return [before, o.n, o.__dict__.get('n')]


def check_nearer_plain_value_takes_the_store():
    o = Y2()
    o.x = 8
    return [o.x, o.__dict__.get('x'), '_x' in o.__dict__]


def check_nearer_def_takes_the_store():
    o = Y3()
    o.x = 9
    return [o.x, o.__dict__.get('x'), '_x' in o.__dict__]


def check_async_mock_keeps_its_side_effect():
    from unittest.mock import AsyncMock

    def f(a, b):
        return a + b
    m = AsyncMock(side_effect=f)
    return [m.side_effect is f, asyncio.run(m(1, 5))]


def check_async_mock_side_effect_set_later():
    from unittest.mock import AsyncMock
    m = AsyncMock()
    m.side_effect = KeyError('k')
    try:
        asyncio.run(m())
    except KeyError as e:
        return ['KeyError', str(e)]
    return ['no error']


def _results():
    checks = {
        'store_reaches_the_setter': check_store_reaches_the_setter,
        'object_setattr_reaches_the_setter': check_object_setattr_reaches_the_setter,
        'type_built_class': check_type_built_class,
        'delete_reaches_the_deleter': check_delete_reaches_the_deleter,
        'user_data_descriptor': check_user_data_descriptor,
        'read_only_property_refuses': check_read_only_property_refuses,
        'non_data_descriptor_is_shadowed': check_non_data_descriptor_is_shadowed,
        'nearer_plain_value_takes_the_store': check_nearer_plain_value_takes_the_store,
        'nearer_def_takes_the_store': check_nearer_def_takes_the_store,
        'async_mock_keeps_its_side_effect': check_async_mock_keeps_its_side_effect,
        'async_mock_side_effect_set_later': check_async_mock_side_effect_set_later,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'store_reaches_the_setter': [5, 5, False],
    'object_setattr_reaches_the_setter': [6, False],
    'type_built_class': [7, False],
    'delete_reaches_the_deleter': ['deleted', False],
    'user_data_descriptor': [('set', 2), 'deleted', False],
    'read_only_property_refuses': ['AttributeError', "property 'ro' of 'Y' object has no setter", False],
    'non_data_descriptor_is_shadowed': ['from GetOnly', 4, 4],
    'nearer_plain_value_takes_the_store': [8, 8, False],
    'nearer_def_takes_the_store': [9, 9, False],
    'async_mock_keeps_its_side_effect': [True, 6],
    'async_mock_side_effect_set_later': ['KeyError', "'k'"],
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
