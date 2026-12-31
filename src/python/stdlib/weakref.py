"""Weak reference support for Python.

This module is an implementation of PEP 205:

https://peps.python.org/pep-0205/
"""

# CPython's Lib/weakref.py and Lib/_weakrefset.py (3.14.8) over Grail's own
# _weakref, whose ``ref'' is the Smalltalk class WeakReference, an ephemeron
# underneath (docs/Weakref.md).
#
# GRAIL DEVIATIONS, each marked where it is made:
#
#   * abc.py needs WeakSet to define ABCMeta, so nothing here may import
#     collections.abc at the top.  The dictionaries therefore do not subclass
#     MutableMapping.  They define what they would inherit from it, and
#     collections.abc registers them, as CPython does WeakSet.
#   * Databases hold instances of these classes (Flask commits a proxy to its
#     app, zoneinfo a WeakValueDictionary), and gemdb refuses to load a module
#     that no longer defines a class with stored instances, or gives it other
#     bases.  So WeakSet is defined here and _weakrefset re-exports it, and the
#     proxy classes keep their class statements' names, _Proxy and
#     _CallableProxy.
#   * A callback that removes a container's entry runs at any message send, in
#     the middle of the container's own dict included.  So it only notes the
#     dead reference (_removals), and _commit_removals drops it.
#   * A committed reference reads as dead in every later session.  A
#     container's entries are the session's (__session_local__), and the first
#     use in a later session drops the ones it was committed with.
#   * The proxies are Python, where CPython's are C.

# Naming convention: Variables named "wr" are weak reference objects;
# they are called this instead of "ref" to avoid name collisions with
# the module-global ref() function imported from _weakref.

from _weakref import (
     getweakrefcount,
     getweakrefs,
     ReferenceType,
     _remove_dead_weakref,
     _collect,
     _holding_callbacks,
     _proxy_ref,
     _removals,
     _shared_proxy)

from _grail_session import SessionDict as _SessionDict
import sys

# GRAIL: _weakref.ref is a function there; the class is what is subclassed.
ref = ReferenceType

__all__ = ["ref", "proxy", "getweakrefcount", "getweakrefs",
           "WeakKeyDictionary", "ReferenceType", "ProxyType",
           "CallableProxyType", "ProxyTypes", "WeakValueDictionary",
           "WeakSet", "WeakMethod", "finalize"]

_GenericAlias = type(list[int])


def _is_mapping(obj):
    # GRAIL: isinstance(obj, _collections_abc.Mapping); see the top.
    if isinstance(obj, (dict, WeakValueDictionary, WeakKeyDictionary)):
        return True
    from collections.abc import Mapping
    return isinstance(obj, Mapping)


# --- Proxies ---------------------------------------------------------------

def proxy(object, callback=None, /):
    """Create a proxy object that weakly references 'object'.

    'callback', if given, is called with a reference to the
    proxy when 'object' is about to be finalized.
    """
    if callback is None:
        shared = _shared_proxy(object)
        if shared is not None:
            return shared
    p = _new_object(CallableProxyType if callable(object) else ProxyType)
    _set_attribute(p, '_Proxy__ref', _proxy_ref(object, callback, p))
    return p


_new_object = object.__new__
_get_attribute = object.__getattribute__
_set_attribute = object.__setattr__


def _live(p):
    """The object of proxy p."""
    obj = _get_attribute(p, '_Proxy__ref')()
    if obj is None:
        raise ReferenceError("weakly-referenced object no longer exists")
    return obj


def _unwrap(obj):
    """obj, or the object it is a proxy to, as each operand of a proxy's
    operators is taken."""
    return _live(obj) if isinstance(obj, _Proxy) else obj


class _Proxy:
    __slots__ = ("__ref",)
    __qualname__ = 'ProxyType'

    def __new__(cls, *args, **kwargs):
        raise TypeError(f"cannot create 'weakref.{cls.__name__}' instances")

    def __getattribute__(self, name):
        return getattr(_live(self), _unwrap(name))

    def __setattr__(self, name, value):
        setattr(_live(self), name, value)

    def __delattr__(self, name):
        delattr(_live(self), name)

    def __repr__(self):
        obj = _get_attribute(self, '_Proxy__ref')()
        if obj is None:
            return "<weakproxy at %#x; dead>" % id(self)
        t = type(obj)
        name = t.__qualname__
        if t.__module__ not in ('builtins', '__main__'):
            name = t.__module__ + '.' + name
        return "<weakproxy at %#x; to '%s' at %#x>" % (id(self), name, id(obj))

    def __str__(self):
        return str(_live(self))

    def __bytes__(self):
        return _live(self).__bytes__()

    def __reversed__(self):
        return _live(self).__reversed__()

    __hash__ = None

    def __eq__(self, other):
        return _live(self) == _unwrap(other)

    def __ne__(self, other):
        return _live(self) != _unwrap(other)

    def __lt__(self, other):
        return _live(self) < _unwrap(other)

    def __le__(self, other):
        return _live(self) <= _unwrap(other)

    def __gt__(self, other):
        return _live(self) > _unwrap(other)

    def __ge__(self, other):
        return _live(self) >= _unwrap(other)

    def __bool__(self):
        return bool(_live(self))

    def __len__(self):
        return len(_live(self))

    def __contains__(self, value):
        return value in _live(self)

    def __getitem__(self, key):
        return _live(self)[_unwrap(key)]

    def __setitem__(self, key, value):
        _live(self)[key] = value

    def __delitem__(self, key):
        del _live(self)[key]

    def __iter__(self):
        return iter(_live(self))

    def __next__(self):
        obj = _live(self)
        if not hasattr(type(obj), '__next__'):
            raise TypeError("Weakref proxy referenced a non-iterator "
                            f"'{type(obj).__name__:.200}' object")
        return next(obj)

    def __int__(self):
        return int(_live(self))

    def __float__(self):
        return float(_live(self))

    def __index__(self):
        return _live(self).__index__()

    def __neg__(self):
        return -_live(self)

    def __pos__(self):
        return +_live(self)

    def __abs__(self):
        return abs(_live(self))

    def __invert__(self):
        return ~_live(self)

    def __divmod__(self, other):
        return divmod(_live(self), _unwrap(other))

    def __rdivmod__(self, other):
        return divmod(_unwrap(other), _live(self))

    def __pow__(self, other, modulus=None):
        return pow(_live(self), _unwrap(other), _unwrap(modulus))

    def __rpow__(self, other, modulus=None):
        return pow(_unwrap(other), _live(self), _unwrap(modulus))

    def __ipow__(self, other):
        obj = _live(self)
        obj **= _unwrap(other)
        return obj

    def __add__(self, other):
        return _live(self) + _unwrap(other)

    def __radd__(self, other):
        return _unwrap(other) + _live(self)

    def __iadd__(self, other):
        obj = _live(self)
        obj += _unwrap(other)
        return obj

    def __sub__(self, other):
        return _live(self) - _unwrap(other)

    def __rsub__(self, other):
        return _unwrap(other) - _live(self)

    def __isub__(self, other):
        obj = _live(self)
        obj -= _unwrap(other)
        return obj

    def __mul__(self, other):
        return _live(self) * _unwrap(other)

    def __rmul__(self, other):
        return _unwrap(other) * _live(self)

    def __imul__(self, other):
        obj = _live(self)
        obj *= _unwrap(other)
        return obj

    def __matmul__(self, other):
        return _live(self) @ _unwrap(other)

    def __rmatmul__(self, other):
        return _unwrap(other) @ _live(self)

    def __imatmul__(self, other):
        obj = _live(self)
        obj @= _unwrap(other)
        return obj

    def __truediv__(self, other):
        return _live(self) / _unwrap(other)

    def __rtruediv__(self, other):
        return _unwrap(other) / _live(self)

    def __itruediv__(self, other):
        obj = _live(self)
        obj /= _unwrap(other)
        return obj

    def __floordiv__(self, other):
        return _live(self) // _unwrap(other)

    def __rfloordiv__(self, other):
        return _unwrap(other) // _live(self)

    def __ifloordiv__(self, other):
        obj = _live(self)
        obj //= _unwrap(other)
        return obj

    def __mod__(self, other):
        return _live(self) % _unwrap(other)

    def __rmod__(self, other):
        return _unwrap(other) % _live(self)

    def __imod__(self, other):
        obj = _live(self)
        obj %= _unwrap(other)
        return obj

    def __lshift__(self, other):
        return _live(self) << _unwrap(other)

    def __rlshift__(self, other):
        return _unwrap(other) << _live(self)

    def __ilshift__(self, other):
        obj = _live(self)
        obj <<= _unwrap(other)
        return obj

    def __rshift__(self, other):
        return _live(self) >> _unwrap(other)

    def __rrshift__(self, other):
        return _unwrap(other) >> _live(self)

    def __irshift__(self, other):
        obj = _live(self)
        obj >>= _unwrap(other)
        return obj

    def __and__(self, other):
        return _live(self) & _unwrap(other)

    def __rand__(self, other):
        return _unwrap(other) & _live(self)

    def __iand__(self, other):
        obj = _live(self)
        obj &= _unwrap(other)
        return obj

    def __xor__(self, other):
        return _live(self) ^ _unwrap(other)

    def __rxor__(self, other):
        return _unwrap(other) ^ _live(self)

    def __ixor__(self, other):
        obj = _live(self)
        obj ^= _unwrap(other)
        return obj

    def __or__(self, other):
        return _live(self) | _unwrap(other)

    def __ror__(self, other):
        return _unwrap(other) | _live(self)

    def __ior__(self, other):
        obj = _live(self)
        obj |= _unwrap(other)
        return obj


class _CallableProxy(_Proxy):
    # GRAIL: a subclass of ProxyType, which CPython's is not, so that stored
    # proxies keep their class's base; see the top.
    __slots__ = ()
    __qualname__ = 'CallableProxyType'

    def __call__(self, /, *args, **kwargs):
        return _live(self)(*args, **kwargs)


_Proxy.__name__ = 'ProxyType'
_CallableProxy.__name__ = 'CallableProxyType'
ProxyType = _Proxy
CallableProxyType = _CallableProxy
ProxyTypes = (ProxyType, CallableProxyType)


# --- Containers ------------------------------------------------------------

class WeakSet:
    __session_local__ = ('data', '_remove')      # GRAIL: see the top

    def __init__(self, data=None):
        self.data = set()
        self._remove = _removals(self)
        if data is not None:
            self.update(data)

    # GRAIL: what the container was committed with, or an instance an older
    # Grail stored, has no entries of this session's.
    def __getattr__(self, name):
        if name == 'data':
            self.data = set()
            return self.data
        if name == '_remove':
            self._remove = _removals(self)
            return self._remove
        raise AttributeError(f"{type(self).__name__!r} object has no "
                             f"attribute {name!r}", name=name, obj=self)

    def _commit_removals(self):
        dead = self._remove.take()
        if dead is None:
            dead = [wr for wr in self.data if wr() is None]
        for wr in dead:
            self.data.discard(wr)

    def __iter__(self):
        for itemref in self.data.copy():
            item = itemref()
            if item is not None:
                # Caveat: the iterator will keep a strong reference to
                # `item` until it is resumed or closed.
                yield item

    def __len__(self):
        if self._remove.due:
            self._commit_removals()
        return len(self.data)

    def __contains__(self, item):
        try:
            wr = ref(item)
        except TypeError:
            return False
        return wr in self.data

    def __reduce__(self):
        return self.__class__, (list(self),), self.__getstate__()

    def add(self, item):
        if self._remove.due:
            self._commit_removals()
        self.data.add(ref(item, self._remove))

    def clear(self):
        self.data.clear()

    def copy(self):
        return self.__class__(self)

    def pop(self):
        while True:
            try:
                itemref = self.data.pop()
            except KeyError:
                raise KeyError('pop from empty WeakSet') from None
            item = itemref()
            if item is not None:
                return item

    def remove(self, item):
        self.data.remove(ref(item))

    def discard(self, item):
        self.data.discard(ref(item))

    def update(self, other):
        for element in other:
            self.add(element)

    def __ior__(self, other):
        self.update(other)
        return self

    def difference(self, other):
        newset = self.copy()
        newset.difference_update(other)
        return newset
    __sub__ = difference

    def difference_update(self, other):
        self.__isub__(other)
    def __isub__(self, other):
        if self is other:
            self.data.clear()
        else:
            self.data.difference_update(ref(item) for item in other)
        return self

    def intersection(self, other):
        return self.__class__(item for item in other if item in self)
    __and__ = intersection

    def intersection_update(self, other):
        self.__iand__(other)
    def __iand__(self, other):
        self.data.intersection_update(ref(item) for item in other)
        return self

    def issubset(self, other):
        if self._remove.due:
            self._commit_removals()
        return self.data.issubset(ref(item) for item in other)
    __le__ = issubset

    def __lt__(self, other):
        if self._remove.due:
            self._commit_removals()
        return self.data < set(map(ref, other))

    def issuperset(self, other):
        if self._remove.due:
            self._commit_removals()
        return self.data.issuperset(ref(item) for item in other)
    __ge__ = issuperset

    def __gt__(self, other):
        if self._remove.due:
            self._commit_removals()
        return self.data > set(map(ref, other))

    def __eq__(self, other):
        if not isinstance(other, self.__class__):
            return NotImplemented
        if self._remove.due:
            self._commit_removals()
        return self.data == set(map(ref, other))

    def symmetric_difference(self, other):
        newset = self.copy()
        newset.symmetric_difference_update(other)
        return newset
    __xor__ = symmetric_difference

    def symmetric_difference_update(self, other):
        self.__ixor__(other)
    def __ixor__(self, other):
        if self is other:
            self.data.clear()
        else:
            self.data.symmetric_difference_update(ref(item, self._remove) for item in other)
        return self

    def union(self, other):
        return self.__class__(e for s in (self, other) for e in s)
    __or__ = union

    def isdisjoint(self, other):
        return len(self.intersection(other)) == 0

    def __repr__(self):
        if self._remove.due:
            self._commit_removals()
        return repr(self.data)

    __class_getitem__ = classmethod(_GenericAlias)


class WeakValueDictionary:
    """Mapping class that references values weakly.

    Entries in the dictionary will be discarded when no strong
    reference to the value exists anymore
    """
    # We inherit the constructor without worrying about the input
    # dictionary; since it uses our .update() method, we get the right
    # checks (if the other dictionary is a WeakValueDictionary,
    # objects are unwrapped on the way out, and we always wrap on the
    # way in).

    __session_local__ = ('data', '_remove')      # GRAIL: see the top

    def __init__(self, other=(), /, **kw):
        self._remove = _removals(self)
        self.data = {}
        self.update(other, **kw)

    # GRAIL: what the container was committed with, or an instance an older
    # Grail stored, has no entries of this session's.
    def __getattr__(self, name):
        if name == 'data':
            self.data = {}
            return self.data
        if name == '_remove':
            self._remove = _removals(self)
            return self._remove
        raise AttributeError(f"{type(self).__name__!r} object has no "
                             f"attribute {name!r}", name=name, obj=self)

    def _commit_removals(self):
        dead = self._remove.take()
        if dead is None:
            dead = [wr for wr in self.data.values() if wr() is None]
        for wr in dead:
            _remove_dead_weakref(self.data, wr.key)

    def __getitem__(self, key):
        o = self.data[key]()
        if o is None:
            raise KeyError(key)
        else:
            return o

    def __delitem__(self, key):
        del self.data[key]

    def __len__(self):
        if self._remove.due:
            self._commit_removals()
        return len(self.data)

    def __contains__(self, key):
        try:
            o = self.data[key]()
        except KeyError:
            return False
        return o is not None

    def __repr__(self):
        return "<%s at %#x>" % (self.__class__.__name__, id(self))

    def __setitem__(self, key, value):
        if self._remove.due:
            self._commit_removals()
        self.data[key] = _keyed_ref(value, self._remove, key)

    def copy(self):
        new = WeakValueDictionary()
        for key, wr in self.data.copy().items():
            o = wr()
            if o is not None:
                new[key] = o
        return new

    __copy__ = copy

    def __deepcopy__(self, memo):
        from copy import deepcopy
        new = self.__class__()
        for key, wr in self.data.copy().items():
            o = wr()
            if o is not None:
                new[deepcopy(key, memo)] = o
        return new

    def get(self, key, default=None):
        try:
            wr = self.data[key]
        except KeyError:
            return default
        else:
            o = wr()
            if o is None:
                # This should only happen
                return default
            else:
                return o

    def items(self):
        for k, wr in self.data.copy().items():
            v = wr()
            if v is not None:
                yield k, v

    def keys(self):
        for k, wr in self.data.copy().items():
            if wr() is not None:
                yield k

    __iter__ = keys

    def itervaluerefs(self):
        """Return an iterator that yields the weak references to the values.

        The references are not guaranteed to be 'live' at the time
        they are used, so the result of calling the references needs
        to be checked before being used.  This can be used to avoid
        creating references that will cause the garbage collector to
        keep the values around longer than needed.

        """
        yield from self.data.copy().values()

    def values(self):
        for wr in self.data.copy().values():
            obj = wr()
            if obj is not None:
                yield obj

    def popitem(self):
        while True:
            key, wr = self.data.popitem()
            o = wr()
            if o is not None:
                return key, o

    def pop(self, key, *args):
        try:
            o = self.data.pop(key)()
        except KeyError:
            o = None
        if o is None:
            if args:
                return args[0]
            else:
                raise KeyError(key)
        else:
            return o

    def setdefault(self, key, default=None):
        if self._remove.due:
            self._commit_removals()
        try:
            o = self.data[key]()
        except KeyError:
            o = None
        if o is None:
            self.data[key] = _keyed_ref(default, self._remove, key)
            return default
        else:
            return o

    def update(self, other=None, /, **kwargs):
        if self._remove.due:
            self._commit_removals()
        d = self.data
        if other is not None:
            if not hasattr(other, "items"):
                other = dict(other)
            for key, o in other.items():
                d[key] = _keyed_ref(o, self._remove, key)
        for key, o in kwargs.items():
            d[key] = _keyed_ref(o, self._remove, key)

    def valuerefs(self):
        """Return a list of weak references to the values.

        The references are not guaranteed to be 'live' at the time
        they are used, so the result of calling the references needs
        to be checked before being used.  This can be used to avoid
        creating references that will cause the garbage collector to
        keep the values around longer than needed.

        """
        return list(self.data.copy().values())

    def __ior__(self, other):
        self.update(other)
        return self

    def __or__(self, other):
        if _is_mapping(other):
            c = self.copy()
            c.update(other)
            return c
        return NotImplemented

    def __ror__(self, other):
        if _is_mapping(other):
            c = self.__class__()
            c.update(other)
            c.update(self)
            return c
        return NotImplemented

    # GRAIL: what CPython's inherits from MutableMapping; see the top.

    __reversed__ = None
    __class_getitem__ = classmethod(_GenericAlias)

    def __eq__(self, other):
        if not _is_mapping(other):
            return NotImplemented
        return dict(self.items()) == dict(other.items())

    def clear(self):
        self.data.clear()


# GRAIL: KeyedRef(ob, callback, key) by the shorter way, without the general
# construction of a class that defines __new__ and __init__.
_new_ref = ref.__new__


def _keyed_ref(ob, callback, key):
    wr = _new_ref(KeyedRef, ob, callback)
    wr.key = key
    return wr


class KeyedRef(ref):
    """Specialized reference that includes a key corresponding to the value.

    This is used in the WeakValueDictionary to avoid having to create
    a function object for each key stored in the mapping.  A shared
    callback object can use the 'key' attribute of a KeyedRef instead
    of getting a reference to the key from an enclosing scope.

    """

    __slots__ = "key",

    def __new__(type, ob, callback, key):
        self = ref.__new__(type, ob, callback)
        self.key = key
        return self

    def __init__(self, ob, callback, key):
        super().__init__(ob, callback)


class WeakKeyDictionary:
    """ Mapping class that references keys weakly.

    Entries in the dictionary will be discarded when there is no
    longer a strong reference to the key. This can be used to
    associate additional data with an object owned by other parts of
    an application without adding attributes to those objects. This
    can be especially useful with objects that override attribute
    accesses.
    """

    __session_local__ = ('data', '_remove')      # GRAIL: see the top

    def __init__(self, dict=None):
        self.data = {}
        self._remove = _removals(self)
        if dict is not None:
            self.update(dict)

    # GRAIL: what the container was committed with, or an instance an older
    # Grail stored, has no entries of this session's.
    def __getattr__(self, name):
        if name == 'data':
            self.data = {}
            return self.data
        if name == '_remove':
            self._remove = _removals(self)
            return self._remove
        raise AttributeError(f"{type(self).__name__!r} object has no "
                             f"attribute {name!r}", name=name, obj=self)

    def _commit_removals(self):
        dead = self._remove.take()
        if dead is None:
            dead = [wr for wr in self.data if wr() is None]
        for wr in dead:
            self.data.pop(wr, None)

    def __delitem__(self, key):
        del self.data[ref(key)]

    def __getitem__(self, key):
        return self.data[ref(key)]

    def __len__(self):
        if self._remove.due:
            self._commit_removals()
        return len(self.data)

    def __repr__(self):
        return "<%s at %#x>" % (self.__class__.__name__, id(self))

    def __setitem__(self, key, value):
        if self._remove.due:
            self._commit_removals()
        self.data[ref(key, self._remove)] = value

    def copy(self):
        new = WeakKeyDictionary()
        for key, value in self.data.copy().items():
            o = key()
            if o is not None:
                new[o] = value
        return new

    __copy__ = copy

    def __deepcopy__(self, memo):
        from copy import deepcopy
        new = self.__class__()
        for key, value in self.data.copy().items():
            o = key()
            if o is not None:
                new[o] = deepcopy(value, memo)
        return new

    def get(self, key, default=None):
        return self.data.get(ref(key),default)

    def __contains__(self, key):
        try:
            wr = ref(key)
        except TypeError:
            return False
        return wr in self.data

    def items(self):
        for wr, value in self.data.copy().items():
            key = wr()
            if key is not None:
                yield key, value

    def keys(self):
        for wr in self.data.copy():
            obj = wr()
            if obj is not None:
                yield obj

    __iter__ = keys

    def values(self):
        for wr, value in self.data.copy().items():
            if wr() is not None:
                yield value

    def keyrefs(self):
        """Return a list of weak references to the keys.

        The references are not guaranteed to be 'live' at the time
        they are used, so the result of calling the references needs
        to be checked before being used.  This can be used to avoid
        creating references that will cause the garbage collector to
        keep the keys around longer than needed.

        """
        return list(self.data)

    def popitem(self):
        while True:
            key, value = self.data.popitem()
            o = key()
            if o is not None:
                return o, value

    def pop(self, key, *args):
        return self.data.pop(ref(key), *args)

    def setdefault(self, key, default=None):
        if self._remove.due:
            self._commit_removals()
        return self.data.setdefault(ref(key, self._remove),default)

    def update(self, dict=None, /, **kwargs):
        if self._remove.due:
            self._commit_removals()
        d = self.data
        if dict is not None:
            if not hasattr(dict, "items"):
                dict = type({})(dict)
            for key, value in dict.items():
                d[ref(key, self._remove)] = value
        if len(kwargs):
            self.update(kwargs)

    def __ior__(self, other):
        self.update(other)
        return self

    def __or__(self, other):
        if _is_mapping(other):
            c = self.copy()
            c.update(other)
            return c
        return NotImplemented

    def __ror__(self, other):
        if _is_mapping(other):
            c = self.__class__()
            c.update(other)
            c.update(self)
            return c
        return NotImplemented

    # GRAIL: what CPython's inherits from MutableMapping; see the top.

    __reversed__ = None
    __class_getitem__ = classmethod(_GenericAlias)

    def __eq__(self, other):
        if not _is_mapping(other):
            return NotImplemented
        return dict(self.items()) == dict(other.items())

    def clear(self):
        self.data.clear()


# --- Methods and finalizers -------------------------------------------------

class WeakMethod:
    # GRAIL: the class an older Grail stored WeakMethods as.  One read back
    # from the repository is dead, as every weak reference is, so this only
    # answers that.  It is defined because gemdb refuses a module that stops
    # defining a class with stored instances.

    def __call__(self, *args, **kwargs):
        return None


def _method_died(self_ref, callback):
    def _cb(arg):
        self = self_ref[0]()
        # GRAIL: self can be collected together with its object.
        if self is not None and self._alive:
            self._alive = False
            if callback is not None:
                callback(self)
    return _cb


class _WeakMethod(ref):
    """
    A custom `weakref.ref` subclass which simulates a weak reference to
    a bound method, working around the lifetime problem of bound methods.
    """

    __slots__ = "_func_ref", "_meth_type", "_alive", "__weakref__"
    __qualname__ = 'WeakMethod'

    def __new__(cls, meth, callback=None):
        try:
            obj = meth.__self__
            func = meth.__func__
        except AttributeError:
            raise TypeError("argument should be a bound method, not {}"
                            .format(type(meth))) from None
        # GRAIL: the callback is made in a function of its own.  A nested
        # function keeps every variable of the function around it that any
        # block there uses, and here that would be meth, whose object it is
        # the point not to keep.
        self_ref = []
        _cb = _method_died(self_ref, callback)
        self = ref.__new__(cls, obj, _cb)
        self._func_ref = ref(func, _cb)
        self._meth_type = type(meth)
        self._alive = True
        # The self-weakref trick is needed to avoid creating a reference
        # cycle.
        self_ref.append(ref(self))
        return self

    def __call__(self):
        obj = super().__call__()
        func = self._func_ref()
        if obj is None or func is None:
            return None
        return self._meth_type(func, obj)

    def __eq__(self, other):
        if isinstance(other, WeakMethod):
            if not self._alive or not other._alive:
                return self is other
            return ref.__eq__(self, other) and self._func_ref == other._func_ref
        return NotImplemented

    def __ne__(self, other):
        if isinstance(other, WeakMethod):
            if not self._alive or not other._alive:
                return self is not other
            return ref.__ne__(self, other) or self._func_ref != other._func_ref
        return NotImplemented

    __hash__ = ref.__hash__

_WeakMethod.__name__ = 'WeakMethod'
WeakMethod = _WeakMethod


class _FinalizerRegistry(_SessionDict):
    # GRAIL: a finalizer's callback takes its entry out, and may run in the
    # middle of a store into the same dict.

    __slots__ = ()

    def __setitem__(self, key, value):
        _holding_callbacks(self._dict().__setitem__, (key, value))

    def pop(self, key, default=None):
        return _holding_callbacks(self._dict().pop, (key, default))


class finalize:
    """Class for finalization of weakrefable objects

    finalize(obj, func, *args, **kwargs) returns a callable finalizer
    object which will be called when obj is garbage collected. The
    first time the finalizer is called it evaluates func(*arg, **kwargs)
    and returns the result. After this the finalizer is dead, and
    calling it just returns None.

    When the program exits any remaining finalizers for which the
    atexit attribute is true will be run in reverse order of creation.
    By default atexit is true.
    """

    # Finalizer objects don't have any state of their own.  They are
    # just used as keys to lookup _Info objects in the registry.  This
    # ensures that they cannot be part of a ref-cycle.

    # GRAIL: the registry and what goes with it are the session's.  There is no
    # ``__slots__ = ()'' because a database may hold finalizers of an older
    # Grail, which had attributes.
    _registry = _FinalizerRegistry("weakref.finalize")
    _session = _SessionDict("weakref.finalize state")

    class _Info:
        __slots__ = ("weakref", "func", "args", "kwargs", "atexit", "index")

    def __init__(self, obj, func, /, *args, **kwargs):
        # GRAIL: ``Info'' and ``session'' are read once: self._Info() is slow,
        # and so is each access to a SessionDict.
        Info = self._Info
        session = self._session._dict()
        if not session.get('registered_with_atexit'):
            # We may register the exit function more than once because
            # of a thread race, but that is harmless
            import atexit
            atexit.register(self._exitfunc)
            session['registered_with_atexit'] = True
        info = Info()
        info.weakref = ref(obj, self)
        info.func = func
        info.args = args
        info.kwargs = kwargs or None
        info.atexit = True
        info.index = session['index'] = session.get('index', 0) + 1
        self._registry[self] = info
        session['dirty'] = True

    def __call__(self, _=None):
        """If alive then mark as dead and return func(*args, **kwargs);
        otherwise return None"""
        info = self._registry.pop(self, None)
        if info and not self._session.get('shutdown'):
            return info.func(*info.args, **(info.kwargs or {}))

    def detach(self):
        """If alive then mark as dead and return (obj, func, args, kwargs);
        otherwise return None"""
        info = self._registry.get(self)
        obj = info and info.weakref()
        if obj is not None and self._registry.pop(self, None):
            return (obj, info.func, info.args, info.kwargs or {})

    def peek(self):
        """If alive then return (obj, func, args, kwargs);
        otherwise return None"""
        info = self._registry.get(self)
        obj = info and info.weakref()
        if obj is not None:
            return (obj, info.func, info.args, info.kwargs or {})

    @property
    def alive(self):
        """Whether finalizer is alive"""
        return self in self._registry

    @property
    def atexit(self):
        """Whether finalizer should be called at exit"""
        info = self._registry.get(self)
        return bool(info) and info.atexit

    @atexit.setter
    def atexit(self, value):
        info = self._registry.get(self)
        if info:
            info.atexit = bool(value)

    def __repr__(self):
        info = self._registry.get(self)
        obj = info and info.weakref()
        if obj is None:
            return '<%s object at %#x; dead>' % (type(self).__name__, id(self))
        else:
            return '<%s object at %#x; for %r at %#x>' % \
                (type(self).__name__, id(self), type(obj).__name__, id(obj))

    @classmethod
    def _select_for_exit(cls):
        # Return live finalizers marked for exit, oldest first
        L = [(f,i) for (f,i) in list(cls._registry.items()) if i.atexit]
        L.sort(key=lambda item:item[1].index)
        return [f for (f,i) in L]

    @classmethod
    def _exitfunc(cls):
        # At shutdown invoke finalizers for which atexit is true.
        # This is called once all other non-daemonic threads have been
        # joined.
        reenable_gc = False
        try:
            if cls._registry:
                import gc
                if gc.isenabled():
                    reenable_gc = True
                    gc.disable()
                pending = None
                while True:
                    if pending is None or cls._session.get('dirty'):
                        pending = cls._select_for_exit()
                        cls._session['dirty'] = False
                    if not pending:
                        break
                    f = pending.pop()
                    try:
                        # gc is disabled, so (assuming no daemonic
                        # threads) the following is the only line in
                        # this function which might trigger creation
                        # of a new finalizer
                        f()
                    except Exception:
                        sys.excepthook(*sys.exc_info())
                    assert f not in cls._registry
        finally:
            # prevent any more finalizers from executing during shutdown
            cls._session['shutdown'] = True
            if reenable_gc:
                gc.enable()
