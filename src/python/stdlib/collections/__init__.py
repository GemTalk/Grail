# GRAIL collections.
#
# namedtuple, Counter, ChainMap, UserDict, UserList and UserString are CPython
# 3.14.8's (Lib/collections/__init__.py), and so is OrderedDict, with the
# differences listed above it.  defaultdict, deque and _tuplegetter are C types
# in CPython, written here in Python.
#
# Where a class is CPython's, each line that differs is marked GRAIL.  Those in
# Counter and ChainMap are for speed only: an exception costs about 100 us here,
# where CPython's cost next to nothing, and a bound method kept in a local costs
# more to call than ``self.get(...)`` does.

__all__ = [
    'ChainMap',
    'Counter',
    'OrderedDict',
    'UserDict',
    'UserList',
    'UserString',
    'defaultdict',
    'deque',
    'namedtuple',
]

import sys as _sys
import grail as _grail

from .abc import Mapping, MutableMapping, MutableSequence, Sequence
from .abc import ItemsView as _ItemsView, KeysView as _KeysView
from .abc import ValuesView as _ValuesView
from keyword import iskeyword as _iskeyword
from operator import eq as _eq, ge as _ge, gt as _gt, le as _le, lt as _lt
from operator import index as _index
from operator import itemgetter as _itemgetter
from reprlib import recursive_repr as _recursive_repr
from _grail_session import SessionDict as _SessionDict


class defaultdict(dict):
    """Minimal defaultdict: dict that auto-creates missing keys
    by calling default_factory().
    """

    # CPython's defaultdict has no instance __dict__ (``d.x = 1`` is an
    # AttributeError) and takes no weak reference; a subclass that declares
    # __slots__ is strict, as there (#1693).
    __slots__ = ('default_factory',)

    # As CPython's defdict_init (Modules/_collectionsmodule.c:2460): the
    # factory must be callable or None, and every other argument is dict's.
    def __init__(self, default_factory=None, /, *args, **kwargs):
        if default_factory is not None and not callable(default_factory):
            raise TypeError("first argument must be callable or None")
        self.default_factory = default_factory
        super().__init__(*args, **kwargs)

    # CPython's default_factory is a C member (Py_T_OBJECT), which reads as
    # None once deleted; a slot would raise AttributeError.
    def __delattr__(self, name):
        if name == 'default_factory':
            self.default_factory = None
        else:
            super().__delattr__(name)

    # As CPython's defdict_missing (Modules/_collectionsmodule.c:2230): the
    # value is stored with setdefault semantics, so a factory that itself
    # filled the key leaves that value in place and is what [] answers
    # (test_factory_conflict_with_set_value).
    def __missing__(self, key):
        if self.default_factory is None:
            raise KeyError(key)
        value = self.default_factory()
        return dict.setdefault(self, key, value)

    # As CPython's defdict_or (Modules/_collectionsmodule.c:2409): the result
    # is the defaultdict operand's class, with its factory, built the way
    # copy() builds one.  ``|='' is dict's.
    def __or__(self, other):
        if not isinstance(other, dict):
            return NotImplemented
        new = type(self)(self.default_factory, self)
        new.update(other)
        return new

    def __ror__(self, other):
        if not isinstance(other, dict):
            return NotImplemented
        new = type(self)(self.default_factory, other)
        new.update(self)
        return new

    # dict.copy() answers a plain dict for a subclass, as CPython's does;
    # defaultdict, as in CPython, overrides it to keep its type and factory.
    def copy(self):
        return type(self)(self.default_factory, self)

    __copy__ = copy

    def __getitem__(self, key):
        if key in self:
            return super().__getitem__(key)
        return self.__missing__(key)

    # CPython's defaultdict has its own repr, and pprint dispatches on
    # ``type(obj).__repr__``, keeping a separate entry for dict's and for
    # defaultdict's.  Inherited, the two were the same method, so pprint's
    # defaultdict entry replaced dict's and every plain dict was printed as
    # a defaultdict (test_pickle's CommandLineTest).
    # A defaultdict that contains itself needs no guard here: dict.__repr__
    # catches the cycle, so the inner one prints as ``defaultdict(f, {...})'',
    # which is CPython's output too.
    # The FACTORY does need one: CPython's defdict_repr wraps the factory's
    # repr in Py_ReprEnter (Modules/_collectionsmodule.c:2383), so a factory
    # whose __repr__ reprs the defaultdict prints as ``...'' the second time
    # round instead of recursing (gh-145492, test_repr_recursive_factory).
    # Same order as CPython too: the dict part first, then the factory.
    def __repr__(self):
        base = dict.__repr__(self)
        factory = self.default_factory
        if factory is None:
            factory_repr = 'None'
        elif id(factory) in _defaultdict_factory_repr_running:
            factory_repr = '...'
        else:
            _defaultdict_factory_repr_running[id(factory)] = True
            try:
                factory_repr = repr(factory)
            finally:
                _defaultdict_factory_repr_running.pop(id(factory), None)
        return '%s(%s, %s)' % (type(self).__name__, factory_repr, base)


# The default factories whose repr a defaultdict.__repr__ is building -- the
# set Py_ReprEnter keeps for CPython's defdict_repr.  Per SESSION (#2939): a
# module-level set is committed with the deployed module, and every repr()
# wrote it.
_defaultdict_factory_repr_running = _SessionDict('collections.defaultdict_factory_repr')


################################################################################
### OrderedDict
################################################################################

# CPython 3.14.8's pure-Python OrderedDict (Lib/collections/__init__.py), which
# replaced Grail's own: a dict subclass that kept its order in a parallel list,
# so a delete or move_to_end was O(n), keys()/values()/items() answered lists
# rather than views, and a subclass whose __init__ did not call OrderedDict's
# had no order at all (test_ordered_dict).  Three differences, each marked GRAIL:
#
# * The list is linked directly.  CPython makes the root and every prev link a
#   weakref proxy so that the list holds no reference cycle, which refcounting
#   could not free.  GemStone's collector reclaims cycles, and a read through
#   Grail's weakref proxy costs about 2.5 times a slot read.
# * pop's "no default given" sentinel is module-level, not the class-private
#   ``__marker''.  A mangled class-body name read by a DEFAULT expression
#   resolved when collections was loaded from source but not once it was
#   deployed (``NameError: _OrderedDict__marker'').
# * != is the C type's, not the pure-Python class's.  Grail's OrderedDict
#   stands in for CPython's default one, which is C, and its odict_richcompare
#   (Objects/odictobject.c) makes != order-sensitive and OrderedDict's own: it
#   never calls a subclass's __eq__.  The pure-Python ``__ne__ =
#   MutableMapping.__ne__'' is object's, which negates whatever a subclass's
#   __eq__ answers (tests/python/ne_from_a_non_bool_eq.py).
#
# One addition, also marked GRAIL: __getattr__ builds the linked list for an
# OrderedDict committed by the Grail before this class, which kept its order
# in an ``_order'' list and never ran this __new__.

class _OrderedDictKeysView(_KeysView):

    def __reversed__(self):
        yield from reversed(self._mapping)

class _OrderedDictItemsView(_ItemsView):

    def __reversed__(self):
        for key in reversed(self._mapping):
            yield (key, self._mapping[key])

class _OrderedDictValuesView(_ValuesView):

    def __reversed__(self):
        for key in reversed(self._mapping):
            yield self._mapping[key]

class _Link(object):
    __slots__ = 'prev', 'next', 'key', '__weakref__'

# GRAIL: see above.
_odict_marker = object()

# GRAIL: the attributes OrderedDict.__getattr__ builds for an instance an
# older Grail committed (see above).
_odict_layout = frozenset({'_OrderedDict__hardroot', '_OrderedDict__root',
                           '_OrderedDict__map'})

class OrderedDict(dict):
    'Dictionary that remembers insertion order'
    # An inherited dict maps keys to values.
    # The inherited dict provides __getitem__, __len__, __contains__, and get.
    # The remaining methods are order-aware.
    # Big-O running times for all methods are the same as regular dictionaries.

    # The internal self.__map dict maps keys to links in a doubly linked list.
    # The circular doubly linked list starts and ends with a sentinel element.
    # The sentinel element never gets deleted (this simplifies the algorithm).
    # The sentinel is in self.__hardroot, and self.__root is the same link.
    # Individual links are kept alive by the hard reference in self.__map.
    # Those hard references disappear when a key is deleted from an OrderedDict.

    def __new__(cls, /, *args, **kwds):
        "Create the ordered dict object and set up the underlying structures."
        self = dict.__new__(cls)
        self.__hardroot = _Link()
        # GRAIL: the root itself, not a weakref proxy of it.
        self.__root = root = self.__hardroot
        root.prev = root.next = root
        self.__map = {}
        return self

    def __init__(self, other=(), /, **kwds):
        '''Initialize an ordered dictionary.  The signature is the same as
        regular dictionaries.  Keyword argument order is preserved.
        '''
        self.__update(other, **kwds)

    # GRAIL: an OrderedDict committed by a Grail before this class kept its
    # order in an ``_order'' list of keys and has none of the attributes
    # __new__ sets, so after an upgrade the first method to read one raised
    # AttributeError (tests/scripts/run_grail_upgrade_test.sh release=c8cbc92).
    # The first read of one builds all three from ``_order'' -- a key it
    # lacks comes after, in the dict's own order -- and drops ``_order'', so
    # the instance's next commit stores it in this layout.  __getattr__ runs
    # only once ordinary lookup has missed, which an instance __new__ made
    # never does for these names.  Any other name misses again through
    # object.__getattribute__, which raises the AttributeError ordinary
    # lookup would have, CPython's type name included.
    def __getattr__(self, name):
        if name not in _odict_layout:
            return object.__getattribute__(self, name)
        try:
            order = list(object.__getattribute__(self, '_order'))
        except AttributeError:
            order = []
        else:
            del self._order
        keys = [key for key in order if dict.__contains__(self, key)]
        listed = set(keys)
        keys.extend(key for key in dict.keys(self) if key not in listed)
        self.__hardroot = root = _Link()
        root.prev = root.next = root
        self.__root = root
        self.__map = links = {}
        for key in keys:
            links[key] = link = _Link()
            last = root.prev
            link.prev, link.next, link.key = last, root, key
            last.next = link
            root.prev = link
        return object.__getattribute__(self, name)

    def __setitem__(self, key, value,
                    dict_setitem=dict.__setitem__, Link=_Link):
        'od.__setitem__(i, y) <==> od[i]=y'
        # Setting a new item creates a new link at the end of the linked list,
        # and the inherited dictionary is updated with the new key/value pair.
        if key not in self:
            self.__map[key] = link = Link()
            root = self.__root
            last = root.prev
            link.prev, link.next, link.key = last, root, key
            last.next = link
            # GRAIL: the link itself, not a weakref proxy of it.
            root.prev = link
        dict_setitem(self, key, value)

    def __delitem__(self, key, dict_delitem=dict.__delitem__):
        'od.__delitem__(y) <==> del od[y]'
        # Deleting an existing item uses self.__map to find the link which gets
        # removed by updating the links in the predecessor and successor nodes.
        dict_delitem(self, key)
        link = self.__map.pop(key)
        link_prev = link.prev
        link_next = link.next
        link_prev.next = link_next
        link_next.prev = link_prev
        link.prev = None
        link.next = None

    def __iter__(self):
        'od.__iter__() <==> iter(od)'
        # Traverse the linked list in order.
        root = self.__root
        curr = root.next
        while curr is not root:
            yield curr.key
            curr = curr.next

    def __reversed__(self):
        'od.__reversed__() <==> reversed(od)'
        # Traverse the linked list in reverse order.
        root = self.__root
        curr = root.prev
        while curr is not root:
            yield curr.key
            curr = curr.prev

    def clear(self):
        'od.clear() -> None.  Remove all items from od.'
        root = self.__root
        root.prev = root.next = root
        self.__map.clear()
        dict.clear(self)

    def popitem(self, last=True):
        '''Remove and return a (key, value) pair from the dictionary.

        Pairs are returned in LIFO order if last is true or FIFO order if false.
        '''
        if not self:
            raise KeyError('dictionary is empty')
        root = self.__root
        if last:
            link = root.prev
            link_prev = link.prev
            link_prev.next = root
            root.prev = link_prev
        else:
            link = root.next
            link_next = link.next
            root.next = link_next
            link_next.prev = root
        key = link.key
        del self.__map[key]
        value = dict.pop(self, key)
        return key, value

    def move_to_end(self, key, last=True):
        '''Move an existing element to the end (or beginning if last is false).

        Raise KeyError if the element does not exist.
        '''
        link = self.__map[key]
        link_prev = link.prev
        link_next = link.next
        soft_link = link_next.prev
        link_prev.next = link_next
        link_next.prev = link_prev
        root = self.__root
        if last:
            last = root.prev
            link.prev = last
            link.next = root
            root.prev = soft_link
            last.next = link
        else:
            first = root.next
            link.prev = root
            link.next = first
            first.prev = soft_link
            root.next = link

    def __sizeof__(self):
        sizeof = _sys.getsizeof
        n = len(self) + 1                       # number of links including root
        size = sizeof(self.__dict__)            # instance dictionary
        size += sizeof(self.__map) * 2          # internal dict and inherited dict
        size += sizeof(self.__hardroot) * n     # link objects
        size += sizeof(self.__root) * n         # proxy objects
        return size

    update = __update = MutableMapping.update

    def keys(self):
        "D.keys() -> a set-like object providing a view on D's keys"
        return _OrderedDictKeysView(self)

    def items(self):
        "D.items() -> a set-like object providing a view on D's items"
        return _OrderedDictItemsView(self)

    def values(self):
        "D.values() -> an object providing a view on D's values"
        return _OrderedDictValuesView(self)

    # GRAIL: the C type's != (see above), not ``MutableMapping.__ne__''.
    def __ne__(self, other):
        result = OrderedDict.__eq__(self, other)
        if result is NotImplemented:
            return result
        return not result

    def pop(self, key, default=_odict_marker):
        '''od.pop(k[,d]) -> v, remove specified key and return the corresponding
        value.  If key is not found, d is returned if given, otherwise KeyError
        is raised.

        '''
        marker = _odict_marker
        result = dict.pop(self, key, marker)
        if result is not marker:
            # The same as in __delitem__().
            link = self.__map.pop(key)
            link_prev = link.prev
            link_next = link.next
            link_prev.next = link_next
            link_next.prev = link_prev
            link.prev = None
            link.next = None
            return result
        if default is marker:
            raise KeyError(key)
        return default

    def setdefault(self, key, default=None):
        '''Insert key with a value of default if key is not in the dictionary.

        Return the value for key if key is in the dictionary, else default.
        '''
        if key in self:
            return self[key]
        self[key] = default
        return default

    @_recursive_repr()
    def __repr__(self):
        'od.__repr__() <==> repr(od)'
        # GRAIL: the C type's (odict_repr), which reads its own size and order
        # and not a subclass's __len__ and __iter__; a subclass's keys() it asks.
        cls = type(self)
        if not dict.__len__(self):
            return '%s()' % cls.__name__
        if cls.keys is OrderedDict.keys:
            keys = OrderedDict.__iter__(self)
        else:
            keys = self.keys()
        return '%s(%r)' % (cls.__name__, {key: self[key] for key in keys})

    def __reduce__(self):
        'Return state information for pickling'
        state = self.__getstate__()
        if state:
            if isinstance(state, tuple):
                state, slots = state
            else:
                slots = {}
            state = state.copy()
            slots = slots.copy()
            for k in vars(OrderedDict()):
                state.pop(k, None)
                slots.pop(k, None)
            if slots:
                state = state, slots
            else:
                state = state or None
        return self.__class__, (), state, None, iter(self.items())

    def copy(self):
        'od.copy() -> a shallow copy of od'
        return self.__class__(self)

    @classmethod
    def fromkeys(cls, iterable, value=None):
        '''Create a new ordered dictionary with keys from iterable and values set to value.
        '''
        self = cls()
        for key in iterable:
            self[key] = value
        return self

    def __eq__(self, other):
        '''od.__eq__(y) <==> od==y.  Comparison to another OD is order-sensitive
        while comparison to a regular mapping is order-insensitive.

        '''
        if isinstance(other, OrderedDict):
            return dict.__eq__(self, other) and all(map(_eq, self, other))
        return dict.__eq__(self, other)

    def __ior__(self, other):
        self.update(other)
        return self

    def __or__(self, other):
        if not isinstance(other, dict):
            return NotImplemented
        new = self.__class__(self)
        new.update(other)
        return new

    def __ror__(self, other):
        if not isinstance(other, dict):
            return NotImplemented
        new = self.__class__(other)
        new.update(self)
        return new


class _deque_iterator:
    """Iterator over a deque.

    A deque is TEMPORARILY IMMUTABLE while it is being iterated: CPython's
    dequeiter compares the deque's mutation counter against the one it
    snapshotted, raises RuntimeError('deque mutated during iteration') on the
    next __next__ after any structural change, and latches its remaining count
    to zero at that moment (dequeiter_next / dequeiter_len in _collectionsmodule.c).

    Grail's deque used to hand out ``iter(self._items)`` -- a plain
    list_iterator, which happily kept going after a mutation and kept reporting
    a remaining count, so test_iterlen's TestDeque/TestDequeReversed
    test_immutable_during_iteration saw no RuntimeError at all.

    The counter (rather than a simple length comparison) is what catches a
    same-size mutation such as ``d.pop(); d.append(x)`` or ``d.rotate()``.
    """

    _reverse = False

    def __init__(self, dq, index=0):
        # index is how many elements the iterator has passed: the second
        # argument __reduce__ gives a copied or pickled one.
        if not isinstance(dq, deque):
            raise TypeError('argument 1 must be collections.deque, not '
                            + type(dq).__name__)
        size = len(dq._items)
        if index:
            index = min(max(_index(index), 0), size)
        self._deque = dq
        self._state = dq._state
        self._counter = size - index
        self._index = size - 1 - index if self._reverse else index

    def __iter__(self):
        return self

    def __next__(self):
        if self._deque._state != self._state:
            # Latched: the iteration can never be completed, so the length hint
            # must read 0 from here on (the len(it) == len(list(it)) invariant).
            # CPython's reverse iterator asks first whether it is finished, and
            # its forward one does not.
            if self._reverse and self._counter <= 0:
                raise StopIteration
            self._counter = 0
            raise RuntimeError("deque mutated during iteration")
        if self._counter <= 0:
            raise StopIteration
        item = self._deque._items[self._index]
        self._index = self._index - 1 if self._reverse else self._index + 1
        self._counter -= 1
        return item

    def __length_hint__(self):
        """Private method returning an estimate of len(list(it))."""
        return self._counter

    def __reduce__(self):
        """Return state information for pickling."""
        return type(self), (self._deque, len(self._deque._items) - self._counter)


class _deque_reverse_iterator(_deque_iterator):
    """The type of ``reversed(deque)`` -- a distinct class from the forward
    iterator so ``type(reversed(d))(d)`` reconstructs a REVERSE iterator, as
    CPython's _deque_reverse_iterator does (test_deque test_reversed_new)."""

    _reverse = True


def _required_slice_index(value):
    """value as a start or stop that may not be None, as CPython's
    _PyEval_SliceIndexNotNone converts it: an int or an object with
    __index__, else the TypeError every such bound raises, which names no
    type."""
    if not hasattr(type(value), '__index__'):
        raise TypeError('slice indices must be integers or have an __index__ method')
    import operator
    return operator.index(value)


def _ssize(value):
    """value as an argument CPython converts to a Py_ssize_t."""
    n = _index(value)
    if not -_sys.maxsize - 1 <= n <= _sys.maxsize:
        raise OverflowError('Python int too large to convert to C ssize_t')
    return n


def _deque_index(value, dq):
    """value as an index into dq, which takes no slice: the position, or
    CPython's TypeError or IndexError.  The size is read last, since an
    __index__ may change the deque."""
    if not hasattr(type(value), '__index__'):
        raise TypeError('sequence index must be integer, not %r'
                        % type(value).__name__)
    i = _index(value)
    size = len(dq._items)
    if -size <= i < size:
        return i
    if not -_sys.maxsize - 1 <= i <= _sys.maxsize:
        raise IndexError("cannot fit 'int' into an index-sized integer")
    raise IndexError('deque index out of range')


def _deque_compare(a, b, op):
    """deque_richcompare (Modules/_collectionsmodule.c): op of the first two
    elements that differ, else of the sizes.  An element's __eq__ may change
    either deque, which ends the comparison as it ends an iteration."""
    xs, ys = a._items, b._items
    a_state, b_state = a._state, b._state
    a_size, b_size = len(xs), len(ys)
    for i in range(a_size if a_size < b_size else b_size):
        x, y = xs[i], ys[i]
        if x is not y and not x == y:
            return bool(op(x, y))
        if a._state != a_state or b._state != b_state:
            raise RuntimeError('deque mutated during iteration')
    return op(a_size, b_size)


def _deque_refuses(other, reflected):
    """Is ``deque * other'' or ``deque + other'' an error at once?  Not when
    other's class has an operation of its own that has yet to be asked; a
    built-in type's only repeats why it cannot."""
    return (type(other).__module__ == 'builtins'
            or not hasattr(type(other), reflected))


def _deque_times(n):
    """n as the number of times a deque is repeated, or NotImplemented when its
    class may know how to multiply a deque."""
    if not hasattr(type(n), '__index__'):
        if _deque_refuses(n, '__rmul__'):
            raise TypeError("can't multiply sequence by non-int of type %r"
                            % type(n).__name__)
        return NotImplemented
    n = _index(n)
    if not -_sys.maxsize - 1 <= n <= _sys.maxsize:
        raise OverflowError("cannot fit 'int' into an index-sized integer")
    return n


def _deque_misapplied(name, obj):
    """CPython's TypeError for a deque method handed a self that is no deque:
    ``deque.append(thing, x)``.  CPython's methods are C method descriptors,
    which check their self before they run (test_descr's
    test_specialized_method_calls_check_types).  These are Python functions,
    which do not, so each mutator below raises this once its first slot read
    has failed -- a deque never gets there, so it pays only for the try."""
    return TypeError("descriptor %r for 'collections.deque' objects doesn't "
                     "apply to a %r object" % (name, type(obj).__name__))


# What deque() is given when it is given nothing: None is an error.
_NO_ITEMS = object()


class deque:
    """A list-like sequence optimized for data accesses near its endpoints."""
    # Backed by a list: append and pop are O(1) amortized.
    __class_getitem__ = classmethod(type(list[int]))  # types.GenericAlias, as CPython's

    # CPython's deque has no instance __dict__, so ``d.x = 1`` is an
    # AttributeError and a subclass may ask for one with
    # ``__slots__ = ('__dict__',)`` (test_deque's DequeWithSlots) -- which a
    # class statement refuses over a base that already supplies a __dict__.
    # _state is bumped by every structural mutation so a live _deque_iterator
    # can detect one (CPython's deque->state); as a slot it can no longer also
    # be a class-level default.
    __slots__ = ('_items', '_maxlen', '_state', '__weakref__')

    # ids of deques whose __repr__ is currently on the stack, so a
    # self-referential deque (``d.append(d)``) renders the recursive slot as
    # ``[...]`` instead of recursing forever (CPython's Py_ReprEnter).  Per
    # SESSION (#2939): a set here is committed with the class, and every
    # repr() wrote it.
    _repr_running = _SessionDict('collections.deque_repr')

    # deque is unhashable (it is mutable): defining __eq__ below without a
    # __hash__ already makes instances unhashable (Grail applies Python's
    # __eq__-without-__hash__ rule), so an explicit ``__hash__ = None`` is both
    # redundant AND harmful -- it makes hash(deque) (the CLASS) return None,
    # which breaks pickle's ``type(obj) in _ITER_TYPES`` lookup.

    def ___grailFillNew___(self):
        """The state CPython's deque.__new__ gives an instance.  Grail calls
        this from __new__ (Object class >> ___grailFilledByNew___), and not for
        ``deque(...)'' itself, whose __init__ below sets the same."""
        self._items = []
        self._maxlen = None
        self._state = 0

    def __init__(self, iterable=_NO_ITEMS, maxlen=None):
        """Initialize self.  See help(type(self)) for accurate signature."""
        if maxlen is not None:
            if not isinstance(maxlen, int):
                raise TypeError('an integer is required')
            maxlen = _ssize(maxlen)
            if maxlen < 0:
                raise ValueError("maxlen must be non-negative")
        self._items = []
        self._maxlen = maxlen
        self._state = 0
        if iterable is not _NO_ITEMS:
            # deque's own extend, whatever a subclass defines.
            deque.extend(self, iterable)

    @property
    def maxlen(self):
        """maximum size of a deque or None if unbounded"""
        return self._maxlen

    def append(self, item):
        """Add an element to the right side of the deque."""
        try:
            self._state += 1
        except AttributeError:
            if isinstance(self, deque):
                raise
            raise _deque_misapplied('append', self) from None
        self._items.append(item)
        if self.maxlen is not None:
            while len(self._items) > self.maxlen:
                self._items.pop(0)

    def appendleft(self, item):
        """Add an element to the left side of the deque."""
        try:
            self._state += 1
        except AttributeError:
            if isinstance(self, deque):
                raise
            raise _deque_misapplied('appendleft', self) from None
        self._items.insert(0, item)
        if self.maxlen is not None:
            while len(self._items) > self.maxlen:
                self._items.pop()

    def pop(self):
        """Remove and return the rightmost element."""
        try:
            items = self._items
        except AttributeError:
            if isinstance(self, deque):
                raise
            raise _deque_misapplied('pop', self) from None
        if not items:
            raise IndexError("pop from an empty deque")
        self._state += 1
        return items.pop()

    def popleft(self):
        """Remove and return the leftmost element."""
        try:
            items = self._items
        except AttributeError:
            if isinstance(self, deque):
                raise
            raise _deque_misapplied('popleft', self) from None
        if not items:
            raise IndexError("pop from an empty deque")
        self._state += 1
        return items.pop(0)

    def extend(self, iterable):
        """Extend the right side of the deque with elements from the iterable."""
        # ``d.extend(d)`` snapshots first, exactly as CPython's deque_extend
        # does (``if (deque == iterable) ... PySequence_List``).  Without the
        # snapshot the append would trip the mutation guard the iterator now
        # enforces and raise RuntimeError; CPython doubles the deque instead.
        if not isinstance(self, deque):
            raise _deque_misapplied('extend', self)
        if iterable is self:
            iterable = list(self._items)
        # Appended here and not by self.append, which a subclass may override
        # and CPython's extend does not call.
        maxlen = self._maxlen
        for item in iterable:
            self._state += 1
            items = self._items
            items.append(item)
            if maxlen is not None and len(items) > maxlen:
                items.pop(0)

    def extendleft(self, iterable):
        """Extend the left side of the deque with elements from the iterable."""
        if not isinstance(self, deque):
            raise _deque_misapplied('extendleft', self)
        if iterable is self:
            iterable = list(self._items)
        maxlen = self._maxlen
        for item in iterable:
            self._state += 1
            items = self._items
            items.insert(0, item)
            if maxlen is not None and len(items) > maxlen:
                items.pop()

    def clear(self):
        """Remove all elements from the deque."""
        try:
            self._state += 1
        except AttributeError:
            if isinstance(self, deque):
                raise
            raise _deque_misapplied('clear', self) from None
        self._items = []

    def remove(self, value):
        """Remove first occurrence of value."""
        # ``x is value or x == value'': every element search in CPython goes
        # through PyObject_RichCompareBool, which short-circuits on IDENTITY
        # before calling __eq__.  Without it a value that is not equal to
        # itself is unfindable in a container that holds it -- nan being the
        # standard case (test_contains: nan must be found in deque([nan])).
        items = self._items
        state = self._state
        for i in range(len(items)):
            x = items[i]
            found = x is value or x == value
            # An IndexError, where the other searches raise a RuntimeError.
            if self._state != state:
                raise IndexError("deque mutated during iteration")
            if found:
                self._state += 1
                del items[i]
                return
        raise ValueError("deque.remove(x): x not in deque")

    def count(self, value):
        """Return number of occurrences of value."""
        # Comparison may mutate the deque (an element's __eq__ that clears it),
        # which CPython reports as ``RuntimeError: deque mutated during
        # iteration`` -- so re-check the mutation counter each step (a
        # comparison that itself raises, e.g. BadCompare, just propagates).
        state = self._state
        n = len(self._items)
        c = 0
        i = 0
        while i < n:
            if self._state != state:
                raise RuntimeError("deque mutated during iteration")
            # identity before __eq__ -- see the note in remove()
            if self._items[i] is value or self._items[i] == value:
                c += 1
            i += 1
        if self._state != state:
            raise RuntimeError("deque mutated during iteration")
        return c

    def index(self, value, start=0, stop=_sys.maxsize):
        """Return first index of value.

        Raises ValueError if the value is not present."""
        # start and stop are slice indices that may not be None
        # (_PyEval_SliceIndexNotNone, Python/ceval.c:3098, deque_index's
        # converter): an int or an __index__ object, and anything else is
        # CPython's TypeError.  Then they normalise like list.index's:
        # negatives count from the end and both clamp into [0, len] (so
        # ``d.index(x, 0, 4)`` on a length-3 deque searches 0..2 and raises
        # ValueError, not IndexError -- bug 24913).
        start = _required_slice_index(start)
        stop = _required_slice_index(stop)
        n = len(self._items)
        if start < 0:
            start = max(n + start, 0)
        elif start > n:
            start = n
        if stop < 0:
            stop = max(n + stop, 0)
        elif stop > n:
            stop = n
        state = self._state
        i = start
        while i < stop:
            if self._state != state:
                raise RuntimeError("deque mutated during iteration")
            # identity before __eq__ -- see the note in remove()
            if self._items[i] is value or self._items[i] == value:
                return i
            i += 1
        if self._state != state:
            raise RuntimeError("deque mutated during iteration")
        # CPython's wording, which names the method (deque_index in
        # _collectionsmodule.c) rather than repr'ing the value.
        raise ValueError("deque.index(x): x not in deque")

    def insert(self, i, value):
        """Insert value before index."""
        i = _ssize(i)
        if len(self._items) == self._maxlen:
            raise IndexError("deque already at its maximum size")
        self._state += 1
        self._items.insert(i, value)

    # Deque internals kept out of the copy/pickle state (they are reconstructed
    # from the elements + maxlen, not restored as attributes).
    _INTERNAL_ATTRS = ('_items', '_maxlen', '_state')

    def __getstate__(self):
        # Subclass instance attributes to carry through copy/pickle: __dict__
        # entries plus any set __slots__ values (test_deque
        # TestSubclass.test_copy_pickle sets d.x -- a slot -- and d.z -- a
        # __dict__ entry).  None when there is nothing extra.
        state = {}
        d = getattr(self, '__dict__', None)
        if d:
            for k, v in d.items():
                if k not in deque._INTERNAL_ATTRS:
                    state[k] = v
        for klass in type(self).__mro__:
            for name in getattr(klass, '__slots__', ()):
                if name in ('__dict__', '__weakref__') or name in deque._INTERNAL_ATTRS:
                    continue
                try:
                    state[name] = getattr(self, name)
                except AttributeError:
                    pass
        return state or None

    def __setstate__(self, state):
        # setattr (not __dict__.update) so a value belonging to a __slots__
        # descriptor lands in the slot, not a shadowed __dict__ entry.
        if state:
            for k, v in state.items():
                setattr(self, k, v)

    def copy(self):
        """Return a shallow copy of a deque."""
        return self.__copy__()

    def __copy__(self):
        """Return a shallow copy of a deque."""
        # A subclass's instance is made by its class, from the deque, and does
        # not get the attributes of this one: deque_copy_impl.
        cls = type(self)
        if cls is deque:
            return deque(self._items, self._maxlen)
        new = cls(self) if self._maxlen is None else cls(self, self._maxlen)
        if not isinstance(new, deque):
            raise TypeError('%s() must return a deque, not %s'
                            % (cls.__name__, type(new).__name__))
        return new

    def __deepcopy__(self, memo):
        import copy as _copy
        new = self.__class__(maxlen=self._maxlen)
        memo[id(self)] = new
        # Through the iterator: an element's __deepcopy__ may change the deque.
        for item in self:
            new.append(_copy.deepcopy(item, memo))
        st = self.__getstate__()
        if st:
            new.__setstate__({k: _copy.deepcopy(v, memo) for k, v in st.items()})
        return new

    def __reduce__(self):
        """Return state information for pickling."""
        # Pickle support (CPython deque_reduce): reconstruct an EMPTY deque of
        # the right maxlen, then supply the elements as the reduce tuple's
        # ``listitems`` iterator (4th slot) so pickle memoizes the deque BEFORE
        # appending -- a self-referential deque (``d.append(d)``) then resolves
        # its own element through the memo instead of recursing forever
        # (test_pickle_recursive).  Subclass instance attributes ride along as
        # BUILD state.
        state = self.__getstate__()
        # Iterate via the deque's own __iter__ (as CPython's deque_reduce does),
        # so a subclass with a broken __iter__ raises during pickling
        # (test_pickle_recursive's DequeWithBadIter) rather than silently
        # pickling the raw items.
        items = iter(self)
        if self._maxlen is None:
            return (self.__class__, (), state, items)
        return (self.__class__, ((), self._maxlen), state, items)

    def rotate(self, n=1):
        """Rotate the deque n steps to the right.  If n is negative, rotates left."""
        n = _ssize(n)
        k = self._items
        size = len(k)
        if size <= 1:
            return
        self._state += 1
        n = n % size
        if n != 0:
            self._items = k[-n:] + k[:-n]

    def __len__(self):
        return len(self._items)

    def __iter__(self):
        return _deque_iterator(self)

    def __reversed__(self):
        """Return a reverse iterator over the deque."""
        return _deque_reverse_iterator(self)

    def reverse(self):
        """Reverse *IN PLACE*."""
        self._items.reverse()

    def __getitem__(self, i):
        if type(i) is int:
            items = self._items
            size = len(items)
            if -size <= i < size:
                return items[i]
        i = _deque_index(i, self)
        return self._items[i]

    def __setitem__(self, i, value):
        # Item assignment does not invalidate iterators in CPython, so no
        # _state bump.
        if type(i) is int:
            items = self._items
            size = len(items)
            if -size <= i < size:
                items[i] = value
                return
        i = _deque_index(i, self)
        self._items[i] = value

    def __delitem__(self, i):
        i = _deque_index(i, self)
        del self._items[i]
        self._state += 1

    def __contains__(self, item):
        # Membership compares each element, and a comparison may mutate the
        # deque (MutateCmp), which CPython reports as RuntimeError.
        state = self._state
        n = len(self._items)
        i = 0
        while i < n:
            if self._state != state:
                raise RuntimeError("deque mutated during iteration")
            # identity before __eq__ -- see the note in remove()
            if self._items[i] is item or self._items[i] == item:
                return True
            i += 1
        if self._state != state:
            raise RuntimeError("deque mutated during iteration")
        return False

    def __add__(self, other):
        if isinstance(other, deque):
            new = self.__copy__()
            deque.extend(new, other)
            return new
        if _deque_refuses(other, '__radd__'):
            raise TypeError('can only concatenate deque (not "%s") to deque'
                            % type(other).__name__)
        return NotImplemented

    def __iadd__(self, other):
        self.extend(other)
        return self

    def __mul__(self, n):
        n = _deque_times(n)
        if n is NotImplemented:
            return n
        new = self.__copy__()
        return deque.__imul__(new, n)

    def __rmul__(self, n):
        # Asked last: n's class has declined already.
        if not hasattr(type(n), '__index__'):
            if isinstance(n, (str, bytes, bytearray, tuple, list)):
                # Its own repeat comes first, and refuses the deque.
                n = self
            raise TypeError("can't multiply sequence by non-int of type %r"
                            % ('collections.deque' if type(n) is deque
                               else type(n).__name__))
        return deque.__mul__(self, n)

    def __imul__(self, n):
        n = _deque_times(n)
        if n is NotImplemented:
            return n
        items = self._items
        size = len(items)
        if size == 0 or n == 1:
            return self
        self._state += 1
        if n <= 0:
            self._items = []
            return self
        maxlen = self._maxlen
        if maxlen is not None and n * size > maxlen:
            # The last maxlen elements, from as few copies as hold them.
            items = items * ((maxlen + size - 1) // size)
            self._items = items[len(items) - maxlen:]
        else:
            self._items = items * n
        return self

    def __lt__(self, other):
        if isinstance(other, deque):
            return _deque_compare(self, other, _lt)
        return NotImplemented

    def __le__(self, other):
        if isinstance(other, deque):
            return _deque_compare(self, other, _le)
        return NotImplemented

    def __gt__(self, other):
        if isinstance(other, deque):
            return _deque_compare(self, other, _gt)
        return NotImplemented

    def __ge__(self, other):
        if isinstance(other, deque):
            return _deque_compare(self, other, _ge)
        return NotImplemented

    def __eq__(self, other):
        # The elements compare by identity first, so a deque that holds a nan
        # equals one built from the same object (test_contains
        # test_nonreflexive).
        if isinstance(other, deque):
            if self is other:
                return True
            if len(self._items) != len(other._items):
                return False
            return _deque_compare(self, other, _eq)
        return NotImplemented

    # deque's own __eq__, not a subclass's: the C deque never calls one.
    def __ne__(self, other):
        result = deque.__eq__(self, other)
        if result is NotImplemented:
            return result
        return not result

    def __bool__(self):
        return len(self._items) > 0

    def __repr__(self):
        # Self-referential deque (``d.append(d)``) renders the recursive slot as
        # ``[...]`` (CPython Py_ReprEnter), and the maxlen is shown when bounded.
        if id(self) in deque._repr_running:
            return '[...]'
        deque._repr_running[id(self)] = True
        try:
            name = type(self).__name__
            # A list made first, as CPython does: an element's __repr__ may
            # change the deque.
            items = self._items[:] if type(self) is deque else list(self)
            if self._maxlen is not None:
                return "%s(%r, maxlen=%d)" % (name, items, self._maxlen)
            return "%s(%r)" % (name, items)
        finally:
            deque._repr_running.pop(id(self), None)


class _tuplegetter:
    """CPython's per-field namedtuple descriptor, in Python.

    ``Point.x`` on the CLASS is the descriptor itself, whose ``__doc__`` is
    writable; on an INSTANCE it is that instance's tuple slot.  Being a data
    descriptor it also shadows a tuple method of the same name (``index`` and
    ``count``) and refuses a store."""

    def __init__(self, index, doc):
        self._index = index
        self.__doc__ = doc

    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        return tuple.__getitem__(obj, self._index)

    def __set__(self, obj, value):
        raise AttributeError("can't set attribute")

    def __delete__(self, obj):
        raise AttributeError("can't delete attribute")

    def __repr__(self):
        return ('_tuplegetter(' + str(self._index) + ', '
                + repr(self.__doc__) + ')')


class _NtFieldOrTupleMethod:
    # GRAIL: nothing here uses this class.  An earlier Grail put two instances
    # of it on every namedtuple class, as ``index`` and ``count``, and a
    # database keeps those classes with whatever is stored against them.  A
    # deployed module may not stop defining a class that has stored instances,
    # so without it no install over such a database could rebuild collections.
    # It answers for those classes as it always has: the field of that name,
    # or tuple's method.

    def __init__(self, name):
        self._name = name

    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        fields = type(obj)._fields
        if self._name in fields:
            return tuple.__getitem__(obj, tuple.index(fields, self._name))
        if self._name == 'index':
            return obj._nt_tuple_index
        return obj._nt_tuple_count

    def __repr__(self):
        return '<namedtuple field-or-method ' + self._name + '>'


def namedtuple(typename, field_names, *, rename=False, defaults=None, module=None):
    """Returns a new subclass of tuple with named fields.

    >>> Point = namedtuple('Point', ['x', 'y'])
    >>> Point.__doc__                   # docstring for the new class
    'Point(x, y)'
    >>> p = Point(11, y=22)             # instantiate with positional args or keywords
    >>> p[0] + p[1]                     # indexable like a plain tuple
    33
    >>> x, y = p                        # unpack like a regular tuple
    >>> x, y
    (11, 22)
    >>> p.x + p.y                       # fields also accessible by name
    33
    >>> d = p._asdict()                 # convert to a dictionary
    >>> d['x']
    11
    >>> Point(**d)                      # convert from a dictionary
    Point(x=11, y=22)
    >>> p._replace(x=100)               # _replace() is like str.replace() but targets named fields
    Point(x=100, y=22)

    """

    # Validate the field names.  At the user's option, either generate an error
    # message or automatically replace the field name with a valid name.
    if isinstance(field_names, str):
        field_names = field_names.replace(',', ' ').split()
    field_names = list(map(str, field_names))
    typename = _sys.intern(str(typename))

    if rename:
        seen = set()
        for index, name in enumerate(field_names):
            if (not name.isidentifier()
                or _iskeyword(name)
                or name.startswith('_')
                or name in seen):
                field_names[index] = f'_{index}'
            seen.add(name)

    for name in [typename] + field_names:
        if type(name) is not str:
            raise TypeError('Type names and field names must be strings')
        if not name.isidentifier():
            raise ValueError('Type names and field names must be valid '
                             f'identifiers: {name!r}')
        if _iskeyword(name):
            raise ValueError('Type names and field names cannot be a '
                             f'keyword: {name!r}')

    seen = set()
    for name in field_names:
        if name.startswith('_') and not rename:
            raise ValueError('Field names cannot start with an underscore: '
                             f'{name!r}')
        if name in seen:
            raise ValueError(f'Encountered duplicate field name: {name!r}')
        seen.add(name)

    field_defaults = {}
    if defaults is not None:
        defaults = tuple(defaults)
        if len(defaults) > len(field_names):
            raise TypeError('Got more default values than field names')
        field_defaults = dict(reversed(list(zip(reversed(field_names),
                                                reversed(defaults)))))

    # Variables used in the methods and docstrings
    field_names = tuple(map(_sys.intern, field_names))
    num_fields = len(field_names)
    arg_list = ', '.join(field_names)
    if num_fields == 1:
        arg_list += ','
    repr_fmt = '(' + ', '.join(f'{name}=%r' for name in field_names) + ')'
    tuple_new = tuple.__new__
    _dict, _tuple, _len, _map, _zip = dict, tuple, len, map, zip

    # Create all the named tuple methods to be added to the class namespace

    namespace = {
        '_tuple_new': tuple_new,
        '__builtins__': {},
        '__name__': f'namedtuple_{typename}',
    }
    # GRAIL: the defaults are part of the lambda, because assigning __defaults__
    # to a function compiled without them does not bind them (#1714).
    params = arg_list
    if defaults:
        namespace['_defaults'] = defaults
        required = num_fields - len(defaults)
        params = ', '.join(
            name if i < required else f'{name}=_defaults[{i - required}]'
            for i, name in enumerate(field_names))
    code = f'lambda _cls, {params}: _tuple_new(_cls, ({arg_list}))'
    __new__ = eval(code, namespace)
    __new__.__name__ = '__new__'
    __new__.__doc__ = f'Create new instance of {typename}({arg_list})'

    @classmethod
    def _make(cls, iterable):
        result = tuple_new(cls, iterable)
        if _len(result) != num_fields:
            raise TypeError(f'Expected {num_fields} arguments, got {len(result)}')
        return result

    _make.__func__.__doc__ = (f'Make a new {typename} object from a sequence '
                              'or iterable')

    def _replace(self, /, **kwds):
        result = self._make(_map(kwds.pop, field_names, self))
        if kwds:
            raise TypeError(f'Got unexpected field names: {list(kwds)!r}')
        return result

    _replace.__doc__ = (f'Return a new {typename} object replacing specified '
                        'fields with new values')

    def __repr__(self):
        'Return a nicely formatted representation string'
        return self.__class__.__name__ + repr_fmt % self

    def _asdict(self):
        'Return a new dict which maps field names to their values.'
        return _dict(_zip(self._fields, self))

    def __getnewargs__(self):
        'Return self as a plain tuple.  Used by copy and pickle.'
        return _tuple(self)

    # Modify function metadata to help with introspection and debugging
    for method in (
        __new__,
        _make.__func__,
        _replace,
        __repr__,
        _asdict,
        __getnewargs__,
    ):
        method.__qualname__ = f'{typename}.{method.__name__}'

    # Build-up the class namespace dictionary
    # and use type() to build the result class
    class_namespace = {
        '__doc__': f'{typename}({arg_list})',
        '__slots__': (),
        '_fields': field_names,
        '_field_defaults': field_defaults,
        '__new__': __new__,
        '_make': _make,
        '__replace__': _replace,
        '_replace': _replace,
        '__repr__': __repr__,
        '_asdict': _asdict,
        '__getnewargs__': __getnewargs__,
        '__match_args__': field_names,
    }
    for index, name in enumerate(field_names):
        doc = _sys.intern(f'Alias for field number {index}')
        class_namespace[name] = _tuplegetter(index, doc)

    # GRAIL: a module body that is rebuilt gets back the class it built before,
    # keyed by the module and the typename, so instances already stored keep a
    # class that is in use (#1802).  At run time this claims nothing.
    _grail._claim_built_class(typename)
    result = type(typename, (tuple,), class_namespace)
    _grail._claim_built_class(None)

    # For pickling to work, the __module__ variable needs to be set to the frame
    # where the named tuple is created.  Bypass this step in environments where
    # sys._getframe is not defined (Jython for example) or sys._getframe is not
    # defined for arguments greater than 0 (IronPython), or where the user has
    # specified a particular module.
    if module is None:
        try:
            module = _sys._getframemodulename(1) or '__main__'
        except AttributeError:
            try:
                module = _sys._getframe(1).f_globals.get('__name__', '__main__')
            except (AttributeError, ValueError):
                pass
    if module is not None:
        result.__module__ = module

    return result


heapq = None  # Lazily imported


def _count_elements(mapping, iterable):
    "Tally elements from the iterable."
    for elem in iterable:
        mapping[elem] = mapping.get(elem, 0) + 1


class Counter(dict):
    '''Dict subclass for counting hashable items.  Sometimes called a bag
    or multiset.  Elements are stored as dictionary keys and their counts
    are stored as dictionary values.

    When constructed from a Mapping or Counter, the original object's
    values will be used as the initial counts.

    >>> c = Counter('abcdeabcdabcaba')  # count elements from a string

    >>> c.most_common(3)                # three most common elements
    [('a', 5), ('b', 4), ('c', 3)]
    >>> sorted(c)                       # list all unique elements
    ['a', 'b', 'c', 'd', 'e']
    >>> ''.join(sorted(c.elements()))   # list elements with repetitions
    'aaaaabbbbcccdde'
    >>> sum(c.values())                 # total of all counts
    15

    >>> c['a']                          # count of letter 'a'
    5
    >>> for elem in 'shazam':           # update counts from an iterable
    ...     c[elem] += 1                # by adding 1 to each element's count
    >>> c['a']                          # now there are seven 'a'
    7
    >>> del c['b']                      # remove all 'b'
    >>> c['b']                          # now there are zero 'b'
    0

    >>> d = Counter('simsalabim')       # make another counter
    >>> c.update(d)                     # add in the second counter
    >>> c['a']                          # now there are nine 'a'
    9

    >>> c.clear()                       # empty the counter
    >>> c
    Counter()

    Note:  If a count is set to zero or reduced to zero, it will remain
    in the counter until the entry is deleted or the counter is cleared:

    >>> c = Counter('aaabbc')
    >>> c['b'] -= 2                     # reduce the count of 'b' by two
    >>> c.most_common()                 # 'b' is still in, but its count is zero
    [('a', 3), ('c', 1), ('b', 0)]

    '''
    # References:
    #   http://en.wikipedia.org/wiki/Multiset
    #   http://www.gnu.org/software/smalltalk/manual-base/html_node/Bag.html
    #   http://www.java2s.com/Tutorial/Cpp/0380__set-multiset/Catalog0380__set-multiset.htm
    #   http://code.activestate.com/recipes/259174/
    #   Knuth, TAOCP Vol. II section 4.6.3

    def __init__(self, iterable=None, /, **kwds):
        '''Create a new, empty Counter object.  And if given, count elements
        from an input iterable.  Or, initialize the count from another mapping
        of elements to their counts.

        >>> c = Counter()                           # a new, empty counter
        >>> c = Counter('gallahad')                 # a new counter from an iterable
        >>> c = Counter({'a': 4, 'b': 2})           # a new counter from a mapping
        >>> c = Counter(a=4, b=2)                   # a new counter from keyword args

        '''
        super().__init__()
        self.update(iterable, **kwds)

    def __missing__(self, key):
        'The count of elements not in the Counter is zero.'
        # Needed so that self[missing_item] does not raise KeyError
        return 0

    def total(self):
        'Sum of the counts'
        return sum(self.values())

    def most_common(self, n=None):
        '''List the n most common elements and their counts from the most
        common to the least.  If n is None, then list all element counts.

        >>> Counter('abracadabra').most_common(3)
        [('a', 5), ('b', 2), ('r', 2)]

        '''
        # Emulate Bag.sortedByCount from Smalltalk
        if n is None:
            return sorted(self.items(), key=_itemgetter(1), reverse=True)

        # Lazy import to speedup Python startup time
        global heapq
        if heapq is None:
            import heapq

        return heapq.nlargest(n, self.items(), key=_itemgetter(1))

    def elements(self):
        '''Iterator over elements repeating each as many times as its count.

        >>> c = Counter('ABCABC')
        >>> sorted(c.elements())
        ['A', 'A', 'B', 'B', 'C', 'C']

        Knuth's example for prime factors of 1836:  2**2 * 3**3 * 17**1

        >>> import math
        >>> prime_factors = Counter({2: 2, 3: 3, 17: 1})
        >>> math.prod(prime_factors.elements())
        1836

        Note, if an element's count has been set to zero or is a negative
        number, elements() will ignore it.

        '''
        # Emulate Bag.do from Smalltalk and Multiset.begin from C++.
        # GRAIL: a generator, not chain.from_iterable(starmap(repeat, ...)),
        # where every element would end its own repeat() with a StopIteration.
        for elem, count in self.items():
            for _ in range(count):
                yield elem

    # Override dict methods where necessary

    @classmethod
    def fromkeys(cls, iterable, v=None):
        # There is no equivalent method for counters because the semantics
        # would be ambiguous in cases such as Counter.fromkeys('aaabbc', v=2).
        # Initializing counters to zero values isn't necessary because zero
        # is already the default value for counter lookups.  Initializing
        # to one is easily accomplished with Counter(set(iterable)).  For
        # more exotic cases, create a dictionary first using a dictionary
        # comprehension or dict.fromkeys().
        raise NotImplementedError(
            'Counter.fromkeys() is undefined.  Use Counter(iterable) instead.')

    def update(self, iterable=None, /, **kwds):
        '''Like dict.update() but add counts instead of replacing them.

        Source can be an iterable, a dictionary, or another Counter instance.

        >>> c = Counter('which')
        >>> c.update('witch')           # add elements from another iterable
        >>> d = Counter('watch')
        >>> c.update(d)                 # add elements from another counter
        >>> c['h']                      # four 'h' in which, witch, and watch
        4

        '''
        # The regular dict.update() operation makes no sense here because the
        # replace behavior results in some of the original untouched counts
        # being mixed-in with all of the other counts for a mismash that
        # doesn't have a straight-forward interpretation in most counting
        # contexts.  Instead, we implement straight-addition.  Both the inputs
        # and outputs are allowed to contain zero and negative counts.

        if iterable is not None:
            if isinstance(iterable, Mapping):
                if self:
                    for elem, count in iterable.items():
                        self[elem] = count + self.get(elem, 0)  # GRAIL
                else:
                    # fast path when counter is empty
                    super().update(iterable)
            else:
                _count_elements(self, iterable)
        if kwds:
            self.update(kwds)

    def subtract(self, iterable=None, /, **kwds):
        '''Like dict.update() but subtracts counts instead of replacing them.
        Counts can be reduced below zero.  Both the inputs and outputs are
        allowed to contain zero and negative counts.

        Source can be an iterable, a dictionary, or another Counter instance.

        >>> c = Counter('which')
        >>> c.subtract('witch')             # subtract elements from another iterable
        >>> c.subtract(Counter('watch'))    # subtract elements from another counter
        >>> c['h']                          # 2 in which, minus 1 in witch, minus 1 in watch
        0
        >>> c['w']                          # 1 in which, minus 1 in witch, minus 1 in watch
        -1

        '''
        if iterable is not None:
            if isinstance(iterable, Mapping):
                for elem, count in iterable.items():
                    self[elem] = self.get(elem, 0) - count  # GRAIL
            else:
                for elem in iterable:
                    self[elem] = self.get(elem, 0) - 1  # GRAIL
        if kwds:
            self.subtract(kwds)

    def copy(self):
        'Return a shallow copy.'
        return self.__class__(self)

    def __reduce__(self):
        return self.__class__, (dict(self),)

    def __delitem__(self, elem):
        'Like dict.__delitem__() but does not raise KeyError for missing values.'
        if elem in self:
            super().__delitem__(elem)

    def __repr__(self):
        if not self:
            return f'{self.__class__.__name__}()'
        try:
            # dict() preserves the ordering returned by most_common()
            d = dict(self.most_common())
        except TypeError:
            # handle case where values are not orderable
            d = dict(self)
        return f'{self.__class__.__name__}({d!r})'

    # Multiset-style mathematical operations discussed in:
    #       Knuth TAOCP Volume II section 4.6.3 exercise 19
    #       and at http://en.wikipedia.org/wiki/Multiset
    #
    # Outputs guaranteed to only include positive counts.
    #
    # To strip negative and zero counts, add-in an empty counter:
    #       c += Counter()
    #
    # Results are ordered according to when an element is first
    # encountered in the left operand and then by the order
    # encountered in the right operand.
    #
    # When the multiplicities are all zero or one, multiset operations
    # are guaranteed to be equivalent to the corresponding operations
    # for regular sets.
    #     Given counter multisets such as:
    #         cp = Counter(a=1, b=0, c=1)
    #         cq = Counter(c=1, d=0, e=1)
    #     The corresponding regular sets would be:
    #         sp = {'a', 'c'}
    #         sq = {'c', 'e'}
    #     All of the following relations would hold:
    #         set(cp + cq) == sp | sq
    #         set(cp - cq) == sp - sq
    #         set(cp | cq) == sp | sq
    #         set(cp & cq) == sp & sq
    #         (cp == cq) == (sp == sq)
    #         (cp != cq) == (sp != sq)
    #         (cp <= cq) == (sp <= sq)
    #         (cp < cq) == (sp < sq)
    #         (cp >= cq) == (sp >= sq)
    #         (cp > cq) == (sp > sq)

    def __eq__(self, other):
        'True if all counts agree. Missing counts are treated as zero.'
        if not isinstance(other, Counter):
            return NotImplemented
        return all(self[e] == other[e] for c in (self, other) for e in c)

    def __ne__(self, other):
        'True if any counts disagree. Missing counts are treated as zero.'
        if not isinstance(other, Counter):
            return NotImplemented
        return not self == other

    def __le__(self, other):
        'True if all counts in self are a subset of those in other.'
        if not isinstance(other, Counter):
            return NotImplemented
        return all(self[e] <= other[e] for c in (self, other) for e in c)

    def __lt__(self, other):
        'True if all counts in self are a proper subset of those in other.'
        if not isinstance(other, Counter):
            return NotImplemented
        return self <= other and self != other

    def __ge__(self, other):
        'True if all counts in self are a superset of those in other.'
        if not isinstance(other, Counter):
            return NotImplemented
        return all(self[e] >= other[e] for c in (self, other) for e in c)

    def __gt__(self, other):
        'True if all counts in self are a proper superset of those in other.'
        if not isinstance(other, Counter):
            return NotImplemented
        return self >= other and self != other

    def __add__(self, other):
        '''Add counts from two counters.

        >>> Counter('abbb') + Counter('bcc')
        Counter({'b': 4, 'c': 2, 'a': 1})

        '''
        if not isinstance(other, Counter):
            return NotImplemented
        result = Counter()
        for elem, count in self.items():
            newcount = count + other[elem]
            if newcount > 0:
                result[elem] = newcount
        for elem, count in other.items():
            if elem not in self and count > 0:
                result[elem] = count
        return result

    def __sub__(self, other):
        ''' Subtract count, but keep only results with positive counts.

        >>> Counter('abbbc') - Counter('bccd')
        Counter({'b': 2, 'a': 1})

        '''
        if not isinstance(other, Counter):
            return NotImplemented
        result = Counter()
        for elem, count in self.items():
            newcount = count - other[elem]
            if newcount > 0:
                result[elem] = newcount
        for elem, count in other.items():
            if elem not in self and count < 0:
                result[elem] = 0 - count
        return result

    def __or__(self, other):
        '''Union is the maximum of value in either of the input counters.

        >>> Counter('abbb') | Counter('bcc')
        Counter({'b': 3, 'c': 2, 'a': 1})

        '''
        if not isinstance(other, Counter):
            return NotImplemented
        result = Counter()
        for elem, count in self.items():
            other_count = other[elem]
            newcount = other_count if count < other_count else count
            if newcount > 0:
                result[elem] = newcount
        for elem, count in other.items():
            if elem not in self and count > 0:
                result[elem] = count
        return result

    def __and__(self, other):
        ''' Intersection is the minimum of corresponding counts.

        >>> Counter('abbb') & Counter('bcc')
        Counter({'b': 1})

        '''
        if not isinstance(other, Counter):
            return NotImplemented
        result = Counter()
        for elem, count in self.items():
            other_count = other[elem]
            newcount = count if count < other_count else other_count
            if newcount > 0:
                result[elem] = newcount
        return result

    def __pos__(self):
        'Adds an empty counter, effectively stripping negative and zero counts'
        result = Counter()
        for elem, count in self.items():
            if count > 0:
                result[elem] = count
        return result

    def __neg__(self):
        '''Subtracts from an empty counter.  Strips positive and zero counts,
        and flips the sign on negative counts.

        '''
        result = Counter()
        for elem, count in self.items():
            if count < 0:
                result[elem] = 0 - count
        return result

    def _keep_positive(self):
        '''Internal method to strip elements with a negative or zero count'''
        nonpositive = [elem for elem, count in self.items() if not count > 0]
        for elem in nonpositive:
            del self[elem]
        return self

    def __iadd__(self, other):
        '''Inplace add from another counter, keeping only positive counts.

        >>> c = Counter('abbb')
        >>> c += Counter('bcc')
        >>> c
        Counter({'b': 4, 'c': 2, 'a': 1})

        '''
        for elem, count in other.items():
            self[elem] += count
        return self._keep_positive()

    def __isub__(self, other):
        '''Inplace subtract counter, but keep only results with positive counts.

        >>> c = Counter('abbbc')
        >>> c -= Counter('bccd')
        >>> c
        Counter({'b': 2, 'a': 1})

        '''
        for elem, count in other.items():
            self[elem] -= count
        return self._keep_positive()

    def __ior__(self, other):
        '''Inplace union is the maximum of value from either counter.

        >>> c = Counter('abbb')
        >>> c |= Counter('bcc')
        >>> c
        Counter({'b': 3, 'c': 2, 'a': 1})

        '''
        for elem, other_count in other.items():
            count = self[elem]
            if other_count > count:
                self[elem] = other_count
        return self._keep_positive()

    def __iand__(self, other):
        '''Inplace intersection is the minimum of corresponding counts.

        >>> c = Counter('abbb')
        >>> c &= Counter('bcc')
        >>> c
        Counter({'b': 1})

        '''
        for elem, count in self.items():
            other_count = other[elem]
            if other_count < count:
                self[elem] = other_count
        return self._keep_positive()


_marker = object()                      # GRAIL: see ChainMap.__getitem__


class ChainMap(MutableMapping):
    ''' A ChainMap groups multiple dicts (or other mappings) together
    to create a single, updateable view.

    The underlying mappings are stored in a list.  That list is public and can
    be accessed or updated using the *maps* attribute.  There is no other
    state.

    Lookups search the underlying mappings successively until a key is found.
    In contrast, writes, updates, and deletions only operate on the first
    mapping.

    '''

    def __init__(self, *maps):
        '''Initialize a ChainMap by setting *maps* to the given mappings.
        If no mappings are provided, a single empty dictionary is used.

        '''
        self.maps = list(maps) or [{}]          # always at least one map

    def __missing__(self, key):
        raise KeyError(key)

    def __getitem__(self, key):
        for mapping in self.maps:
            # GRAIL: a plain dict, which has no __missing__ to consult, answers
            # for itself whether it has the key; a KeyError costs far more.
            if type(mapping) is dict:
                value = mapping.get(key, _marker)
                if value is not _marker:
                    return value
                continue
            try:
                return mapping[key]             # can't use 'key in mapping' with defaultdict
            except KeyError:
                pass
        return self.__missing__(key)            # support subclasses that define __missing__

    def get(self, key, default=None):
        return self[key] if key in self else default    # needs to make use of __contains__

    def __len__(self):
        return len(set().union(*self.maps))     # reuses stored hash values if possible

    def __iter__(self):
        d = {}
        for mapping in map(dict.fromkeys, reversed(self.maps)):
            d |= mapping                        # reuses stored hash values if possible
        return iter(d)

    def __contains__(self, key):
        for mapping in self.maps:
            if key in mapping:
                return True
        return False

    def __bool__(self):
        return any(self.maps)

    @_recursive_repr()
    def __repr__(self):
        return f'{self.__class__.__name__}({", ".join(map(repr, self.maps))})'

    @classmethod
    def fromkeys(cls, iterable, value=None, /):
        'Create a new ChainMap with keys from iterable and values set to value.'
        return cls(dict.fromkeys(iterable, value))

    def copy(self):
        'New ChainMap or subclass with a new copy of maps[0] and refs to maps[1:]'
        return self.__class__(self.maps[0].copy(), *self.maps[1:])

    __copy__ = copy

    def new_child(self, m=None, **kwargs):      # like Django's Context.push()
        '''New ChainMap with a new map followed by all previous maps.
        If no map is provided, an empty dict is used.
        Keyword arguments update the map or new empty dict.
        '''
        if m is None:
            m = kwargs
        elif kwargs:
            m.update(kwargs)
        return self.__class__(m, *self.maps)

    @property
    def parents(self):                          # like Django's Context.pop()
        'New ChainMap from maps[1:].'
        return self.__class__(*self.maps[1:])

    def __setitem__(self, key, value):
        self.maps[0][key] = value

    def __delitem__(self, key):
        try:
            del self.maps[0][key]
        except KeyError:
            raise KeyError(f'Key not found in the first mapping: {key!r}')

    def popitem(self):
        'Remove and return an item pair from maps[0]. Raise KeyError is maps[0] is empty.'
        try:
            return self.maps[0].popitem()
        except KeyError:
            raise KeyError('No keys found in the first mapping.')

    def pop(self, key, *args):
        'Remove *key* from maps[0] and return its value. Raise KeyError if *key* not in maps[0].'
        try:
            return self.maps[0].pop(key, *args)
        except KeyError:
            raise KeyError(f'Key not found in the first mapping: {key!r}')

    def clear(self):
        'Clear maps[0], leaving maps[1:] intact.'
        self.maps[0].clear()

    def __ior__(self, other):
        self.maps[0].update(other)
        return self

    def __or__(self, other):
        if not isinstance(other, Mapping):
            return NotImplemented
        m = self.copy()
        m.maps[0].update(other)
        return m

    def __ror__(self, other):
        if not isinstance(other, Mapping):
            return NotImplemented
        m = dict(other)
        for child in reversed(self.maps):
            m.update(child)
        return self.__class__(m)


# GRAIL: CPython's UserList, UserDict and UserString derive from the abstract
# classes.  Here they are registered with them, below, and the few methods they
# would inherit are written out at the end of each.  An earlier Grail's had no
# base, and a class whose bases change is a new class: a database that holds an
# instance would have to migrate it before it could load collections again.

class UserList:
    """A more or less complete user-defined wrapper around list objects."""

    def __init__(self, initlist=None):
        self.data = []
        if initlist is not None:
            # XXX should this accept an arbitrary sequence?
            if type(initlist) == type(self.data):
                self.data[:] = initlist
            elif isinstance(initlist, UserList):
                self.data[:] = initlist.data[:]
            else:
                self.data = list(initlist)

    def __repr__(self):
        return repr(self.data)

    def __lt__(self, other):
        return self.data < self.__cast(other)

    def __le__(self, other):
        return self.data <= self.__cast(other)

    def __eq__(self, other):
        return self.data == self.__cast(other)

    def __gt__(self, other):
        return self.data > self.__cast(other)

    def __ge__(self, other):
        return self.data >= self.__cast(other)

    def __cast(self, other):
        return other.data if isinstance(other, UserList) else other

    def __contains__(self, item):
        return item in self.data

    def __len__(self):
        return len(self.data)

    def __getitem__(self, i):
        if isinstance(i, slice):
            return self.__class__(self.data[i])
        else:
            return self.data[i]

    def __setitem__(self, i, item):
        self.data[i] = item

    def __delitem__(self, i):
        del self.data[i]

    def __add__(self, other):
        if isinstance(other, UserList):
            return self.__class__(self.data + other.data)
        elif isinstance(other, type(self.data)):
            return self.__class__(self.data + other)
        return self.__class__(self.data + list(other))

    def __radd__(self, other):
        if isinstance(other, UserList):
            return self.__class__(other.data + self.data)
        elif isinstance(other, type(self.data)):
            return self.__class__(other + self.data)
        return self.__class__(list(other) + self.data)

    def __iadd__(self, other):
        if isinstance(other, UserList):
            self.data += other.data
        elif isinstance(other, type(self.data)):
            self.data += other
        else:
            self.data += list(other)
        return self

    def __mul__(self, n):
        return self.__class__(self.data * n)

    __rmul__ = __mul__

    def __imul__(self, n):
        self.data *= n
        return self

    def __copy__(self):
        inst = self.__class__.__new__(self.__class__)
        inst.__dict__.update(self.__dict__)
        # Create a copy and avoid triggering descriptors
        inst.__dict__["data"] = self.__dict__["data"][:]
        return inst

    def append(self, item):
        self.data.append(item)

    def insert(self, i, item):
        self.data.insert(i, item)

    def pop(self, i=-1):
        return self.data.pop(i)

    def remove(self, item):
        self.data.remove(item)

    def clear(self):
        self.data.clear()

    def copy(self):
        return self.__class__(self)

    def count(self, item):
        return self.data.count(item)

    def index(self, item, *args):
        return self.data.index(item, *args)

    def reverse(self):
        self.data.reverse()

    def sort(self, /, *args, **kwds):
        self.data.sort(*args, **kwds)

    def extend(self, other):
        if isinstance(other, UserList):
            self.data.extend(other.data)
        else:
            self.data.extend(other)

    # GRAIL: from Sequence and MutableSequence.

    def __iter__(self):
        i = 0
        try:
            while True:
                v = self[i]
                yield v
                i += 1
        except IndexError:
            return

    def __reversed__(self):
        for i in reversed(range(len(self))):
            yield self[i]

    __class_getitem__ = classmethod(type(list[int]))  # types.GenericAlias, as CPython's


class UserDict:

    # Start by filling-out the abstract methods
    def __init__(self, dict=None, /, **kwargs):
        self.data = {}
        if dict is not None:
            self.update(dict)
        if kwargs:
            self.update(kwargs)

    def __len__(self):
        return len(self.data)

    def __getitem__(self, key):
        if key in self.data:
            return self.data[key]
        if hasattr(self.__class__, "__missing__"):
            return self.__class__.__missing__(self, key)
        raise KeyError(key)

    def __setitem__(self, key, item):
        self.data[key] = item

    def __delitem__(self, key):
        del self.data[key]

    def __iter__(self):
        return iter(self.data)

    # Modify __contains__ and get() to work like dict
    # does when __missing__ is present.
    def __contains__(self, key):
        return key in self.data

    def get(self, key, default=None):
        if key in self:
            return self[key]
        return default


    # Now, add the methods in dicts but not in MutableMapping
    def __repr__(self):
        return repr(self.data)

    def __or__(self, other):
        if isinstance(other, UserDict):
            return self.__class__(self.data | other.data)
        if isinstance(other, dict):
            return self.__class__(self.data | other)
        return NotImplemented

    def __ror__(self, other):
        if isinstance(other, UserDict):
            return self.__class__(other.data | self.data)
        if isinstance(other, dict):
            return self.__class__(other | self.data)
        return NotImplemented

    def __ior__(self, other):
        if isinstance(other, UserDict):
            self.data |= other.data
        else:
            self.data |= other
        return self

    def __copy__(self):
        inst = self.__class__.__new__(self.__class__)
        inst.__dict__.update(self.__dict__)
        # Create a copy and avoid triggering descriptors
        inst.__dict__["data"] = self.__dict__["data"].copy()
        return inst

    def copy(self):
        if self.__class__ is UserDict:
            return UserDict(self.data.copy())
        import copy
        data = self.data
        try:
            self.data = {}
            c = copy.copy(self)
        finally:
            self.data = data
        c.update(self)
        return c

    @classmethod
    def fromkeys(cls, iterable, value=None):
        d = cls()
        for key in iterable:
            d[key] = value
        return d

    # GRAIL: from Mapping and MutableMapping.

    def keys(self):
        "D.keys() -> a set-like object providing a view on D's keys"
        return _KeysView(self)

    def items(self):
        "D.items() -> a set-like object providing a view on D's items"
        return _ItemsView(self)

    def values(self):
        "D.values() -> an object providing a view on D's values"
        return _ValuesView(self)

    def __eq__(self, other):
        if not isinstance(other, Mapping):
            return NotImplemented
        return dict(self.items()) == dict(other.items())

    __reversed__ = None

    __marker = object()

    def pop(self, key, default=__marker):
        '''D.pop(k[,d]) -> v, remove specified key and return the corresponding value.
          If key is not found, d is returned if given, otherwise KeyError is raised.
        '''
        try:
            value = self[key]
        except KeyError:
            if default is self.__marker:
                raise
            return default
        else:
            del self[key]
            return value

    def popitem(self):
        '''D.popitem() -> (k, v), remove and return some (key, value) pair
           as a 2-tuple; but raise KeyError if D is empty.
        '''
        try:
            key = next(iter(self))
        except StopIteration:
            raise KeyError from None
        value = self[key]
        del self[key]
        return key, value

    def clear(self):
        'D.clear() -> None.  Remove all items from D.'
        try:
            while True:
                self.popitem()
        except KeyError:
            pass

    def update(self, other=(), /, **kwds):
        ''' D.update([E, ]**F) -> None.  Update D from mapping/iterable E and F.
            If E present and has a .keys() method, does:     for k in E.keys(): D[k] = E[k]
            If E present and lacks .keys() method, does:     for (k, v) in E: D[k] = v
            In either case, this is followed by: for k, v in F.items(): D[k] = v
        '''
        if isinstance(other, Mapping):
            for key in other:
                self[key] = other[key]
        elif hasattr(other, "keys"):
            for key in other.keys():
                self[key] = other[key]
        else:
            for key, value in other:
                self[key] = value
        for key, value in kwds.items():
            self[key] = value

    def setdefault(self, key, default=None):
        'D.setdefault(k[,d]) -> D.get(k,d), also set D[k]=d if k not in D'
        try:
            return self[key]
        except KeyError:
            self[key] = default
        return default

    __class_getitem__ = classmethod(type(list[int]))  # types.GenericAlias, as CPython's


class UserString:

    def __init__(self, seq):
        if isinstance(seq, str):
            self.data = seq
        elif isinstance(seq, UserString):
            self.data = seq.data[:]
        else:
            self.data = str(seq)

    def __str__(self):
        return str(self.data)

    def __repr__(self):
        return repr(self.data)

    def __int__(self):
        return int(self.data)

    def __float__(self):
        return float(self.data)

    def __complex__(self):
        return complex(self.data)

    def __hash__(self):
        return hash(self.data)

    def __getnewargs__(self):
        return (self.data[:],)

    def __eq__(self, string):
        if isinstance(string, UserString):
            return self.data == string.data
        return self.data == string

    def __lt__(self, string):
        if isinstance(string, UserString):
            return self.data < string.data
        return self.data < string

    def __le__(self, string):
        if isinstance(string, UserString):
            return self.data <= string.data
        return self.data <= string

    def __gt__(self, string):
        if isinstance(string, UserString):
            return self.data > string.data
        return self.data > string

    def __ge__(self, string):
        if isinstance(string, UserString):
            return self.data >= string.data
        return self.data >= string

    def __contains__(self, char):
        if isinstance(char, UserString):
            char = char.data
        return char in self.data

    def __len__(self):
        return len(self.data)

    def __getitem__(self, index):
        return self.__class__(self.data[index])

    def __add__(self, other):
        if isinstance(other, UserString):
            return self.__class__(self.data + other.data)
        elif isinstance(other, str):
            return self.__class__(self.data + other)
        return self.__class__(self.data + str(other))

    def __radd__(self, other):
        if isinstance(other, str):
            return self.__class__(other + self.data)
        return self.__class__(str(other) + self.data)

    def __mul__(self, n):
        return self.__class__(self.data * n)

    __rmul__ = __mul__

    def __mod__(self, args):
        return self.__class__(self.data % args)

    def __rmod__(self, template):
        return self.__class__(str(template) % self)

    # the following methods are defined in alphabetical order:
    def capitalize(self):
        return self.__class__(self.data.capitalize())

    def casefold(self):
        return self.__class__(self.data.casefold())

    def center(self, width, *args):
        return self.__class__(self.data.center(width, *args))

    def count(self, sub, start=0, end=_sys.maxsize):
        if isinstance(sub, UserString):
            sub = sub.data
        return self.data.count(sub, start, end)

    def removeprefix(self, prefix, /):
        if isinstance(prefix, UserString):
            prefix = prefix.data
        return self.__class__(self.data.removeprefix(prefix))

    def removesuffix(self, suffix, /):
        if isinstance(suffix, UserString):
            suffix = suffix.data
        return self.__class__(self.data.removesuffix(suffix))

    def encode(self, encoding='utf-8', errors='strict'):
        encoding = 'utf-8' if encoding is None else encoding
        errors = 'strict' if errors is None else errors
        return self.data.encode(encoding, errors)

    def endswith(self, suffix, start=0, end=_sys.maxsize):
        return self.data.endswith(suffix, start, end)

    def expandtabs(self, tabsize=8):
        return self.__class__(self.data.expandtabs(tabsize))

    def find(self, sub, start=0, end=_sys.maxsize):
        if isinstance(sub, UserString):
            sub = sub.data
        return self.data.find(sub, start, end)

    def format(self, /, *args, **kwds):
        return self.data.format(*args, **kwds)

    def format_map(self, mapping):
        return self.data.format_map(mapping)

    def index(self, sub, start=0, end=_sys.maxsize):
        if isinstance(sub, UserString):
            sub = sub.data
        return self.data.index(sub, start, end)

    def isalpha(self):
        return self.data.isalpha()

    def isalnum(self):
        return self.data.isalnum()

    def isascii(self):
        return self.data.isascii()

    def isdecimal(self):
        return self.data.isdecimal()

    def isdigit(self):
        return self.data.isdigit()

    def isidentifier(self):
        return self.data.isidentifier()

    def islower(self):
        return self.data.islower()

    def isnumeric(self):
        return self.data.isnumeric()

    def isprintable(self):
        return self.data.isprintable()

    def isspace(self):
        return self.data.isspace()

    def istitle(self):
        return self.data.istitle()

    def isupper(self):
        return self.data.isupper()

    def join(self, seq):
        return self.data.join(seq)

    def ljust(self, width, *args):
        return self.__class__(self.data.ljust(width, *args))

    def lower(self):
        return self.__class__(self.data.lower())

    def lstrip(self, chars=None):
        return self.__class__(self.data.lstrip(chars))

    maketrans = str.maketrans

    def partition(self, sep):
        return self.data.partition(sep)

    def replace(self, old, new, maxsplit=-1):
        if isinstance(old, UserString):
            old = old.data
        if isinstance(new, UserString):
            new = new.data
        return self.__class__(self.data.replace(old, new, maxsplit))

    def rfind(self, sub, start=0, end=_sys.maxsize):
        if isinstance(sub, UserString):
            sub = sub.data
        return self.data.rfind(sub, start, end)

    def rindex(self, sub, start=0, end=_sys.maxsize):
        if isinstance(sub, UserString):
            sub = sub.data
        return self.data.rindex(sub, start, end)

    def rjust(self, width, *args):
        return self.__class__(self.data.rjust(width, *args))

    def rpartition(self, sep):
        return self.data.rpartition(sep)

    def rstrip(self, chars=None):
        return self.__class__(self.data.rstrip(chars))

    def split(self, sep=None, maxsplit=-1):
        return self.data.split(sep, maxsplit)

    def rsplit(self, sep=None, maxsplit=-1):
        return self.data.rsplit(sep, maxsplit)

    def splitlines(self, keepends=False):
        return self.data.splitlines(keepends)

    def startswith(self, prefix, start=0, end=_sys.maxsize):
        return self.data.startswith(prefix, start, end)

    def strip(self, chars=None):
        return self.__class__(self.data.strip(chars))

    def swapcase(self):
        return self.__class__(self.data.swapcase())

    def title(self):
        return self.__class__(self.data.title())

    def translate(self, *args):
        return self.__class__(self.data.translate(*args))

    def upper(self):
        return self.__class__(self.data.upper())

    def zfill(self, width):
        return self.__class__(self.data.zfill(width))

    # GRAIL: from Sequence.

    def __iter__(self):
        i = 0
        try:
            while True:
                v = self[i]
                yield v
                i += 1
        except IndexError:
            return

    def __reversed__(self):
        for i in reversed(range(len(self))):
            yield self[i]

    __class_getitem__ = classmethod(type(list[int]))  # types.GenericAlias, as CPython's


# CPython registers deque with MutableSequence (Lib/collections/__init__.py:49).
MutableSequence.register(deque)
# GRAIL: CPython's derive from these; see UserList.
MutableSequence.register(UserList)
MutableMapping.register(UserDict)
Sequence.register(UserString)
