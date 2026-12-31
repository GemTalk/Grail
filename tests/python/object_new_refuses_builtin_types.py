"""object.__new__ refuses a type whose own __new__ builds the instance.

CPython's ``object.__new__(int)'' is a TypeError that names the __new__ to use
(tp_new_wrapper, Objects/typeobject.c): an instance made by object's __new__
would lack the state the type's methods read.  Grail made one, and the first
method that needed the state failed on it, or gave a wrong answer (#3844).

A class written in Python, and an exception, module or enum of one's own, may
still be made with it, and a subclass of a built-in type still pickles and
copies, which is what Grail's own pickle and copy used it for.

EXPECTED is what CPython 3.14 gives.
"""
import collections
import copy
import datetime
import enum
import io
import itertools
import pickle
import struct
import types
import weakref

r = {}


class M:
    pass


def row(name, f):
    try:
        v = f()
        r[name] = v if isinstance(v, (str, bool)) else type(v).__name__
    except Exception as e:
        r[name] = '%s: %s' % (type(e).__name__, e)


def refuse(t):
    n = t.__name__

    def sub():
        class S(t):
            pass
        return object.__new__(S)

    def mixed():
        class S(M, t):
            pass
        return object.__new__(S)

    def own():
        class S(t):
            def __new__(cls, *args):
                return object.__new__(cls)
        return S()

    def below_own():
        class S(t):
            def __new__(cls, *args):
                return object.__new__(cls)

        class U(S):
            pass
        return U()

    row(n, lambda: object.__new__(t))
    row(n + ' with arguments', lambda: object.__new__(t, 1, 2))
    row(n + ' subclass', sub)
    row(n + ' after a mixin', mixed)
    row(n + ' from its own __new__', own)
    row(n + ' from an inherited __new__', below_own)


for t in (int, float, complex, str, bytes, bytearray, list, tuple, dict, set, frozenset, type, property,
          staticmethod, classmethod, super, zip, map, filter, enumerate, reversed, BaseException, ValueError,
          KeyError, OSError, StopIteration, ExceptionGroup, datetime.date, datetime.datetime, datetime.time,
          datetime.timedelta, weakref.ref, io.StringIO, io.BytesIO, struct.Struct, types.ModuleType,
          itertools.count, itertools.chain, itertools.cycle, itertools.repeat, itertools.product, itertools.groupby):
    refuse(t)
for t in (bool, range, slice, memoryview, types.MappingProxyType, type(None), datetime.timezone, datetime.tzinfo):
    row(t.__name__, lambda: object.__new__(t))


# What it may still make.

class P:
    def __init__(self, a):
        self.a = a


class Q(P):
    def __new__(cls, *args):
        self = object.__new__(cls)
        self.made = True
        return self


class E(enum.Enum):
    def __new__(cls, value):
        self = object.__new__(cls)
        self._value_ = value * 2
        return self
    A = 1


class I(int, enum.Enum):
    A = 1


class N(enum.Enum):
    pass


def own_new(t):
    class S(t):
        def __new__(cls, *args):
            return super().__new__(cls)
    return S("").__class__.__base__ is t


for t in (int, list, dict, set, bytearray, str, bytes, datetime.tzinfo, types.ModuleType, ValueError, weakref.WeakSet):
    row(t.__name__ + '.__new__ of itself', lambda: t.__new__(t))
    row(t.__name__ + ' subclass through super()', lambda: own_new(t))
row('object', lambda: object.__new__(object))
row('a class', lambda: object.__new__(P))
row('a class, no __init__ run', lambda: hasattr(object.__new__(P), 'a'))
row('its own __new__', lambda: Q(1).made and Q(1).a == 1)
row('a mixin of classes', lambda: object.__new__(type('Z', (M, P), {})))
row('UserDict', lambda: object.__new__(collections.UserDict))
row('an enum member', lambda: E.A.value == 2)
row('an int enum', lambda: object.__new__(I))
row('an enum called with nothing', lambda: N())
row('no class', lambda: object.__new__())
row('no class, by keyword', lambda: object.__new__(cls=P))
row('not a type', lambda: object.__new__(3))
row('not a type, with arguments', lambda: object.__new__('x', 1))


# Pickling and copying what it may not.

def round_trips(t, value):
    y = t(value)
    y.extra = 7
    copies = [copy.copy(y), copy.deepcopy(y)]
    copies += [pickle.loads(pickle.dumps(y, p)) for p in range(pickle.HIGHEST_PROTOCOL + 1)]
    copies += [pickle._loads(pickle._dumps(y, p)) for p in range(pickle.HIGHEST_PROTOCOL + 1)]
    return all(type(z) is t and z == y and z.extra == 7 for z in copies)


class L(list):
    pass


class D(dict):
    pass


class S(set):
    pass


class F(frozenset):
    pass


class T(tuple):
    pass


class B(bytearray):
    pass


class O(collections.OrderedDict):
    pass


class OwnL(list):
    def __new__(cls, *args):
        self = super().__new__(cls)
        self.made = True
        return self


class OwnD(dict):
    def __new__(cls, *args):
        self = super().__new__(cls)
        self.made = True
        return self


for t, value in ((L, [1, [2]]), (D, {1: [2]}), (S, {1, 2}), (F, {1, 2}), (T, (1, [2])), (B, b'ab'),
                 (O, {1: 2}), (OwnL, [1, 2]), (OwnD, {1: 2})):
    row('round trips ' + t.__name__, lambda: round_trips(t, value))

EXPECTED = {
    'int': 'TypeError: object.__new__(int) is not safe, use int.__new__()',
    'int with arguments': 'TypeError: object.__new__(int) is not safe, use int.__new__()',
    'int subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'int after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'int from its own __new__': 'TypeError: object.__new__(S) is not safe, use int.__new__()',
    'int from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use int.__new__()',
    'float': 'TypeError: object.__new__(float) is not safe, use float.__new__()',
    'float with arguments': 'TypeError: object.__new__(float) is not safe, use float.__new__()',
    'float subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'float after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'float from its own __new__': 'TypeError: object.__new__(S) is not safe, use float.__new__()',
    'float from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use float.__new__()',
    'complex': 'TypeError: object.__new__(complex) is not safe, use complex.__new__()',
    'complex with arguments': 'TypeError: object.__new__(complex) is not safe, use complex.__new__()',
    'complex subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'complex after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'complex from its own __new__': 'TypeError: object.__new__(S) is not safe, use complex.__new__()',
    'complex from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use complex.__new__()',
    'str': 'TypeError: object.__new__(str) is not safe, use str.__new__()',
    'str with arguments': 'TypeError: object.__new__(str) is not safe, use str.__new__()',
    'str subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'str after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'str from its own __new__': 'TypeError: object.__new__(S) is not safe, use str.__new__()',
    'str from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use str.__new__()',
    'bytes': 'TypeError: object.__new__(bytes) is not safe, use bytes.__new__()',
    'bytes with arguments': 'TypeError: object.__new__(bytes) is not safe, use bytes.__new__()',
    'bytes subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'bytes after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'bytes from its own __new__': 'TypeError: object.__new__(S) is not safe, use bytes.__new__()',
    'bytes from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use bytes.__new__()',
    'bytearray': 'TypeError: object.__new__(bytearray) is not safe, use bytearray.__new__()',
    'bytearray with arguments': 'TypeError: object.__new__(bytearray) is not safe, use bytearray.__new__()',
    'bytearray subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'bytearray after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'bytearray from its own __new__': 'TypeError: object.__new__(S) is not safe, use bytearray.__new__()',
    'bytearray from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use bytearray.__new__()',
    'list': 'TypeError: object.__new__(list) is not safe, use list.__new__()',
    'list with arguments': 'TypeError: object.__new__(list) is not safe, use list.__new__()',
    'list subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'list after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'list from its own __new__': 'TypeError: object.__new__(S) is not safe, use list.__new__()',
    'list from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use list.__new__()',
    'tuple': 'TypeError: object.__new__(tuple) is not safe, use tuple.__new__()',
    'tuple with arguments': 'TypeError: object.__new__(tuple) is not safe, use tuple.__new__()',
    'tuple subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'tuple after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'tuple from its own __new__': 'TypeError: object.__new__(S) is not safe, use tuple.__new__()',
    'tuple from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use tuple.__new__()',
    'dict': 'TypeError: object.__new__(dict) is not safe, use dict.__new__()',
    'dict with arguments': 'TypeError: object.__new__(dict) is not safe, use dict.__new__()',
    'dict subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'dict after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'dict from its own __new__': 'TypeError: object.__new__(S) is not safe, use dict.__new__()',
    'dict from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use dict.__new__()',
    'set': 'TypeError: object.__new__(set) is not safe, use set.__new__()',
    'set with arguments': 'TypeError: object.__new__(set) is not safe, use set.__new__()',
    'set subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'set after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'set from its own __new__': 'TypeError: object.__new__(S) is not safe, use set.__new__()',
    'set from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use set.__new__()',
    'frozenset': 'TypeError: object.__new__(frozenset) is not safe, use frozenset.__new__()',
    'frozenset with arguments': 'TypeError: object.__new__(frozenset) is not safe, use frozenset.__new__()',
    'frozenset subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'frozenset after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'frozenset from its own __new__': 'TypeError: object.__new__(S) is not safe, use frozenset.__new__()',
    'frozenset from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use frozenset.__new__()',
    'type': 'TypeError: object.__new__(type) is not safe, use type.__new__()',
    'type with arguments': 'TypeError: object.__new__(type) is not safe, use type.__new__()',
    'type subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'type after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'type from its own __new__': 'TypeError: object.__new__(S) is not safe, use type.__new__()',
    'type from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use type.__new__()',
    'property': 'TypeError: object.__new__(property) is not safe, use property.__new__()',
    'property with arguments': 'TypeError: object.__new__(property) is not safe, use property.__new__()',
    'property subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'property after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'property from its own __new__': 'TypeError: object.__new__(S) is not safe, use property.__new__()',
    'property from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use property.__new__()',
    'staticmethod': 'TypeError: object.__new__(staticmethod) is not safe, use staticmethod.__new__()',
    'staticmethod with arguments': 'TypeError: object.__new__(staticmethod) is not safe, use '
                                   'staticmethod.__new__()',
    'staticmethod subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'staticmethod after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'staticmethod from its own __new__': 'TypeError: object.__new__(S) is not safe, use staticmethod.__new__()',
    'staticmethod from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use '
                                              'staticmethod.__new__()',
    'classmethod': 'TypeError: object.__new__(classmethod) is not safe, use classmethod.__new__()',
    'classmethod with arguments': 'TypeError: object.__new__(classmethod) is not safe, use '
                                  'classmethod.__new__()',
    'classmethod subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'classmethod after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'classmethod from its own __new__': 'TypeError: object.__new__(S) is not safe, use classmethod.__new__()',
    'classmethod from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use '
                                             'classmethod.__new__()',
    'super': 'TypeError: object.__new__(super) is not safe, use super.__new__()',
    'super with arguments': 'TypeError: object.__new__(super) is not safe, use super.__new__()',
    'super subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'super after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'super from its own __new__': 'TypeError: object.__new__(S) is not safe, use super.__new__()',
    'super from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use super.__new__()',
    'zip': 'TypeError: object.__new__(zip) is not safe, use zip.__new__()',
    'zip with arguments': 'TypeError: object.__new__(zip) is not safe, use zip.__new__()',
    'zip subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'zip after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'zip from its own __new__': 'TypeError: object.__new__(S) is not safe, use zip.__new__()',
    'zip from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use zip.__new__()',
    'map': 'TypeError: object.__new__(map) is not safe, use map.__new__()',
    'map with arguments': 'TypeError: object.__new__(map) is not safe, use map.__new__()',
    'map subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'map after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'map from its own __new__': 'TypeError: object.__new__(S) is not safe, use map.__new__()',
    'map from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use map.__new__()',
    'filter': 'TypeError: object.__new__(filter) is not safe, use filter.__new__()',
    'filter with arguments': 'TypeError: object.__new__(filter) is not safe, use filter.__new__()',
    'filter subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'filter after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'filter from its own __new__': 'TypeError: object.__new__(S) is not safe, use filter.__new__()',
    'filter from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use filter.__new__()',
    'enumerate': 'TypeError: object.__new__(enumerate) is not safe, use enumerate.__new__()',
    'enumerate with arguments': 'TypeError: object.__new__(enumerate) is not safe, use enumerate.__new__()',
    'enumerate subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'enumerate after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'enumerate from its own __new__': 'TypeError: object.__new__(S) is not safe, use enumerate.__new__()',
    'enumerate from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use enumerate.__new__()',
    'reversed': 'TypeError: object.__new__(reversed) is not safe, use reversed.__new__()',
    'reversed with arguments': 'TypeError: object.__new__(reversed) is not safe, use reversed.__new__()',
    'reversed subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'reversed after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'reversed from its own __new__': 'TypeError: object.__new__(S) is not safe, use reversed.__new__()',
    'reversed from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use reversed.__new__()',
    'BaseException': 'TypeError: object.__new__(BaseException) is not safe, use BaseException.__new__()',
    'BaseException with arguments': 'TypeError: object.__new__(BaseException) is not safe, use '
                                    'BaseException.__new__()',
    'BaseException subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'BaseException after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'BaseException from its own __new__': 'TypeError: object.__new__(S) is not safe, use '
                                          'BaseException.__new__()',
    'BaseException from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use '
                                               'BaseException.__new__()',
    'ValueError': 'TypeError: object.__new__(ValueError) is not safe, use ValueError.__new__()',
    'ValueError with arguments': 'TypeError: object.__new__(ValueError) is not safe, use ValueError.__new__()',
    'ValueError subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'ValueError after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'ValueError from its own __new__': 'TypeError: object.__new__(S) is not safe, use ValueError.__new__()',
    'ValueError from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use ValueError.__new__()',
    'KeyError': 'TypeError: object.__new__(KeyError) is not safe, use KeyError.__new__()',
    'KeyError with arguments': 'TypeError: object.__new__(KeyError) is not safe, use KeyError.__new__()',
    'KeyError subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'KeyError after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'KeyError from its own __new__': 'TypeError: object.__new__(S) is not safe, use KeyError.__new__()',
    'KeyError from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use KeyError.__new__()',
    'OSError': 'TypeError: object.__new__(OSError) is not safe, use OSError.__new__()',
    'OSError with arguments': 'TypeError: object.__new__(OSError) is not safe, use OSError.__new__()',
    'OSError subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'OSError after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'OSError from its own __new__': 'TypeError: object.__new__(S) is not safe, use OSError.__new__()',
    'OSError from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use OSError.__new__()',
    'StopIteration': 'TypeError: object.__new__(StopIteration) is not safe, use StopIteration.__new__()',
    'StopIteration with arguments': 'TypeError: object.__new__(StopIteration) is not safe, use '
                                    'StopIteration.__new__()',
    'StopIteration subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'StopIteration after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'StopIteration from its own __new__': 'TypeError: object.__new__(S) is not safe, use '
                                          'StopIteration.__new__()',
    'StopIteration from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use '
                                               'StopIteration.__new__()',
    'ExceptionGroup': 'TypeError: object.__new__(ExceptionGroup) is not safe, use ExceptionGroup.__new__()',
    'ExceptionGroup with arguments': 'TypeError: object.__new__(ExceptionGroup) is not safe, use '
                                     'ExceptionGroup.__new__()',
    'ExceptionGroup subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'ExceptionGroup after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'ExceptionGroup from its own __new__': 'TypeError: object.__new__(S) is not safe, use '
                                           'ExceptionGroup.__new__()',
    'ExceptionGroup from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use '
                                                'ExceptionGroup.__new__()',
    'date': 'TypeError: object.__new__(datetime.date) is not safe, use datetime.date.__new__()',
    'date with arguments': 'TypeError: object.__new__(datetime.date) is not safe, use datetime.date.__new__()',
    'date subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'date after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'date from its own __new__': 'TypeError: object.__new__(S) is not safe, use datetime.date.__new__()',
    'date from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use datetime.date.__new__()',
    'datetime': 'TypeError: object.__new__(datetime.datetime) is not safe, use datetime.datetime.__new__()',
    'datetime with arguments': 'TypeError: object.__new__(datetime.datetime) is not safe, use '
                               'datetime.datetime.__new__()',
    'datetime subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'datetime after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'datetime from its own __new__': 'TypeError: object.__new__(S) is not safe, use datetime.datetime.__new__()',
    'datetime from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use '
                                          'datetime.datetime.__new__()',
    'time': 'TypeError: object.__new__(datetime.time) is not safe, use datetime.time.__new__()',
    'time with arguments': 'TypeError: object.__new__(datetime.time) is not safe, use datetime.time.__new__()',
    'time subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'time after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'time from its own __new__': 'TypeError: object.__new__(S) is not safe, use datetime.time.__new__()',
    'time from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use datetime.time.__new__()',
    'timedelta': 'TypeError: object.__new__(datetime.timedelta) is not safe, use datetime.timedelta.__new__()',
    'timedelta with arguments': 'TypeError: object.__new__(datetime.timedelta) is not safe, use '
                                'datetime.timedelta.__new__()',
    'timedelta subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'timedelta after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'timedelta from its own __new__': 'TypeError: object.__new__(S) is not safe, use '
                                      'datetime.timedelta.__new__()',
    'timedelta from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use '
                                           'datetime.timedelta.__new__()',
    'ReferenceType': 'TypeError: object.__new__(weakref.ReferenceType) is not safe, use '
                     'weakref.ReferenceType.__new__()',
    'ReferenceType with arguments': 'TypeError: object.__new__(weakref.ReferenceType) is not safe, use '
                                    'weakref.ReferenceType.__new__()',
    'ReferenceType subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'ReferenceType after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'ReferenceType from its own __new__': 'TypeError: object.__new__(S) is not safe, use '
                                          'weakref.ReferenceType.__new__()',
    'ReferenceType from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use '
                                               'weakref.ReferenceType.__new__()',
    'StringIO': 'TypeError: object.__new__(_io.StringIO) is not safe, use _io.StringIO.__new__()',
    'StringIO with arguments': 'TypeError: object.__new__(_io.StringIO) is not safe, use _io.StringIO.__new__()',
    'StringIO subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'StringIO after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'StringIO from its own __new__': 'TypeError: object.__new__(S) is not safe, use _io.StringIO.__new__()',
    'StringIO from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use _io.StringIO.__new__()',
    'BytesIO': 'TypeError: object.__new__(_io.BytesIO) is not safe, use _io.BytesIO.__new__()',
    'BytesIO with arguments': 'TypeError: object.__new__(_io.BytesIO) is not safe, use _io.BytesIO.__new__()',
    'BytesIO subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'BytesIO after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'BytesIO from its own __new__': 'TypeError: object.__new__(S) is not safe, use _io.BytesIO.__new__()',
    'BytesIO from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use _io.BytesIO.__new__()',
    'Struct': 'TypeError: object.__new__(_struct.Struct) is not safe, use _struct.Struct.__new__()',
    'Struct with arguments': 'TypeError: object.__new__(_struct.Struct) is not safe, use '
                             '_struct.Struct.__new__()',
    'Struct subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'Struct after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'Struct from its own __new__': 'TypeError: object.__new__(S) is not safe, use _struct.Struct.__new__()',
    'Struct from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use _struct.Struct.__new__()',
    'module': 'TypeError: object.__new__(module) is not safe, use module.__new__()',
    'module with arguments': 'TypeError: object.__new__(module) is not safe, use module.__new__()',
    'module subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'module after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'module from its own __new__': 'TypeError: object.__new__(S) is not safe, use module.__new__()',
    'module from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use module.__new__()',
    'count': 'TypeError: object.__new__(itertools.count) is not safe, use itertools.count.__new__()',
    'count with arguments': 'TypeError: object.__new__(itertools.count) is not safe, use '
                            'itertools.count.__new__()',
    'count subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'count after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'count from its own __new__': 'TypeError: object.__new__(S) is not safe, use itertools.count.__new__()',
    'count from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use itertools.count.__new__()',
    'chain': 'TypeError: object.__new__(itertools.chain) is not safe, use itertools.chain.__new__()',
    'chain with arguments': 'TypeError: object.__new__(itertools.chain) is not safe, use '
                            'itertools.chain.__new__()',
    'chain subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'chain after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'chain from its own __new__': 'TypeError: object.__new__(S) is not safe, use itertools.chain.__new__()',
    'chain from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use itertools.chain.__new__()',
    'cycle': 'TypeError: object.__new__(itertools.cycle) is not safe, use itertools.cycle.__new__()',
    'cycle with arguments': 'TypeError: object.__new__(itertools.cycle) is not safe, use '
                            'itertools.cycle.__new__()',
    'cycle subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'cycle after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'cycle from its own __new__': 'TypeError: object.__new__(S) is not safe, use itertools.cycle.__new__()',
    'cycle from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use itertools.cycle.__new__()',
    'repeat': 'TypeError: object.__new__(itertools.repeat) is not safe, use itertools.repeat.__new__()',
    'repeat with arguments': 'TypeError: object.__new__(itertools.repeat) is not safe, use '
                             'itertools.repeat.__new__()',
    'repeat subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'repeat after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'repeat from its own __new__': 'TypeError: object.__new__(S) is not safe, use itertools.repeat.__new__()',
    'repeat from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use '
                                        'itertools.repeat.__new__()',
    'product': 'TypeError: object.__new__(itertools.product) is not safe, use itertools.product.__new__()',
    'product with arguments': 'TypeError: object.__new__(itertools.product) is not safe, use '
                              'itertools.product.__new__()',
    'product subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'product after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'product from its own __new__': 'TypeError: object.__new__(S) is not safe, use itertools.product.__new__()',
    'product from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use '
                                         'itertools.product.__new__()',
    'groupby': 'TypeError: object.__new__(itertools.groupby) is not safe, use itertools.groupby.__new__()',
    'groupby with arguments': 'TypeError: object.__new__(itertools.groupby) is not safe, use '
                              'itertools.groupby.__new__()',
    'groupby subclass': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'groupby after a mixin': 'TypeError: object.__new__(S) is not safe, use S.__new__()',
    'groupby from its own __new__': 'TypeError: object.__new__(S) is not safe, use itertools.groupby.__new__()',
    'groupby from an inherited __new__': 'TypeError: object.__new__(U) is not safe, use '
                                         'itertools.groupby.__new__()',
    'bool': 'TypeError: object.__new__(bool) is not safe, use bool.__new__()',
    'range': 'TypeError: object.__new__(range) is not safe, use range.__new__()',
    'slice': 'TypeError: object.__new__(slice) is not safe, use slice.__new__()',
    'memoryview': 'TypeError: object.__new__(memoryview) is not safe, use memoryview.__new__()',
    'mappingproxy': 'TypeError: object.__new__(mappingproxy) is not safe, use mappingproxy.__new__()',
    'NoneType': 'TypeError: object.__new__(NoneType) is not safe, use NoneType.__new__()',
    'timezone': 'TypeError: object.__new__(datetime.timezone) is not safe, use datetime.timezone.__new__()',
    'tzinfo': 'TypeError: object.__new__(datetime.tzinfo) is not safe, use datetime.tzinfo.__new__()',
    'int.__new__ of itself': 'int',
    'int subclass through super()': True,
    'list.__new__ of itself': 'list',
    'list subclass through super()': True,
    'dict.__new__ of itself': 'dict',
    'dict subclass through super()': True,
    'set.__new__ of itself': 'set',
    'set subclass through super()': True,
    'bytearray.__new__ of itself': 'bytearray',
    'bytearray subclass through super()': 'TypeError: string argument without an encoding',
    'str.__new__ of itself': '',
    'str subclass through super()': True,
    'bytes.__new__ of itself': 'bytes',
    'bytes subclass through super()': True,
    'tzinfo.__new__ of itself': 'tzinfo',
    'tzinfo subclass through super()': True,
    'module.__new__ of itself': 'module',
    'module subclass through super()': True,
    'ValueError.__new__ of itself': 'ValueError',
    'ValueError subclass through super()': True,
    'WeakSet.__new__ of itself': 'WeakSet',
    'WeakSet subclass through super()': True,
    'object': 'object',
    'a class': 'P',
    'a class, no __init__ run': False,
    'its own __new__': True,
    'a mixin of classes': 'Z',
    'UserDict': 'UserDict',
    'an enum member': True,
    'an int enum': 'TypeError: object.__new__(I) is not safe, use int.__new__()',
    'an enum called with nothing': 'TypeError: EnumType.__call__() missing 1 required positional argument: '
                                   "'value'",
    'no class': 'TypeError: object.__new__(): not enough arguments',
    'no class, by keyword': 'TypeError: object.__new__(): not enough arguments',
    'not a type': 'TypeError: object.__new__(X): X is not a type object (int)',
    'not a type, with arguments': 'TypeError: object.__new__(X): X is not a type object (str)',
    'round trips L': True,
    'round trips D': True,
    'round trips S': True,
    'round trips F': True,
    'round trips T': True,
    'round trips B': True,
    'round trips O': True,
    'round trips OwnL': True,
    'round trips OwnD': True,
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
