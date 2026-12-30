# GRAIL collections - subset matching the Werkzeug / Flask / blinker
# touchpoints: defaultdict (kept from the prior stub), OrderedDict,
# deque, namedtuple, Counter, ChainMap.
#
# Grail's regular dict already preserves insertion order (it inherits
# from KeyValueDictionary, which itself uses ordered insertion), so
# OrderedDict is a thin dict subclass adding the few unique methods
# (move_to_end, popitem(last=False)).  Counter is a dict-with-counts
# subclass.  ChainMap is a wrapper around a list of dicts.

import sys as _sys
import grail as _grail

from .abc import Mapping, MutableMapping, MutableSequence, Sequence
from .abc import ItemsView as _ItemsView, KeysView as _KeysView
from .abc import ValuesView as _ValuesView
from operator import eq as _eq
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
        if not self:
            return '%s()' % (self.__class__.__name__,)
        return '%s(%r)' % (self.__class__.__name__, dict(self.items()))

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

    def __init__(self, dq, reverse=False):
        self._deque = dq
        self._state = dq._state
        self._reverse = reverse
        self._counter = len(dq)
        self._index = self._counter - 1 if reverse else 0

    def __iter__(self):
        return self

    def __next__(self):
        if self._deque._state != self._state:
            # Latched: the iteration can never be completed, so the length hint
            # must read 0 from here on (the len(it) == len(list(it)) invariant).
            self._counter = 0
            raise RuntimeError("deque mutated during iteration")
        if self._counter <= 0:
            raise StopIteration
        item = self._deque._items[self._index]
        self._index = self._index - 1 if self._reverse else self._index + 1
        self._counter -= 1
        return item

    def __length_hint__(self):
        return self._counter


class _deque_reverse_iterator(_deque_iterator):
    """The type of ``reversed(deque)`` -- a distinct class from the forward
    iterator so ``type(reversed(d))(d)`` reconstructs a REVERSE iterator, as
    CPython's _deque_reverse_iterator does (test_deque test_reversed_new)."""

    def __init__(self, dq, reverse=True):
        super().__init__(dq, reverse)


def _required_slice_index(value):
    """value as a start or stop that may not be None, as CPython's
    _PyEval_SliceIndexNotNone converts it: an int or an object with
    __index__, else the TypeError every such bound raises, which names no
    type."""
    if not hasattr(type(value), '__index__'):
        raise TypeError('slice indices must be integers or have an __index__ method')
    import operator
    return operator.index(value)


def _deque_misapplied(name, obj):
    """CPython's TypeError for a deque method handed a self that is no deque:
    ``deque.append(thing, x)``.  CPython's methods are C method descriptors,
    which check their self before they run (test_descr's
    test_specialized_method_calls_check_types).  These are Python functions,
    which do not, so each mutator below raises this once its first slot read
    has failed -- a deque never gets there, so it pays only for the try."""
    return TypeError("descriptor %r for 'collections.deque' objects doesn't "
                     "apply to a %r object" % (name, type(obj).__name__))


class deque:
    """Double-ended queue backed by a list.  O(n) for arbitrary
    indexing, O(1) amortized for append/appendleft/pop/popleft."""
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

    def __init__(self, iterable=None, maxlen=None):
        if maxlen is not None:
            maxlen = maxlen.__index__() if hasattr(maxlen, '__index__') else maxlen
            if maxlen < 0:
                raise ValueError("maxlen must be non-negative")
        self._items = []
        self._maxlen = maxlen
        self._state = 0
        if iterable is not None:
            for item in iterable:
                self.append(item)

    @property
    def maxlen(self):
        """Maximum size of the deque, or None if unbounded.  Read-only, as in
        CPython (``d.maxlen = ...`` raises AttributeError)."""
        return self._maxlen

    def append(self, item):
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
        # ``d.extend(d)`` snapshots first, exactly as CPython's deque_extend
        # does (``if (deque == iterable) ... PySequence_List``).  Without the
        # snapshot the append would trip the mutation guard the iterator now
        # enforces and raise RuntimeError; CPython doubles the deque instead.
        if not isinstance(self, deque):
            raise _deque_misapplied('extend', self)
        if iterable is self:
            iterable = list(self._items)
        for item in iterable:
            self.append(item)

    def extendleft(self, iterable):
        if not isinstance(self, deque):
            raise _deque_misapplied('extendleft', self)
        if iterable is self:
            iterable = list(self._items)
        for item in iterable:
            self.appendleft(item)

    def clear(self):
        try:
            self._state += 1
        except AttributeError:
            if isinstance(self, deque):
                raise
            raise _deque_misapplied('clear', self) from None
        self._items = []

    def remove(self, value):
        """Remove the first occurrence of value.  Raises ValueError
        if absent — matches CPython's list / deque ``remove`` semantics."""
        # ``x is value or x == value'': every element search in CPython goes
        # through PyObject_RichCompareBool, which short-circuits on IDENTITY
        # before calling __eq__.  Without it a value that is not equal to
        # itself is unfindable in a container that holds it -- nan being the
        # standard case (test_contains: nan must be found in deque([nan])).
        for i, x in enumerate(self._items):
            if x is value or x == value:
                self._state += 1
                del self._items[i]
                return
        raise ValueError("deque.remove(x): x not in deque")

    def count(self, value):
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
        self._state += 1
        self._items.insert(i, value)
        if self.maxlen is not None and len(self._items) > self.maxlen:
            raise IndexError("deque already at its maximum size")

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
        return self.__copy__()

    def __copy__(self):
        new = self.__class__(self._items, self._maxlen)
        new.__setstate__(self.__getstate__())
        return new

    def __deepcopy__(self, memo):
        import copy as _copy
        new = self.__class__(maxlen=self._maxlen)
        memo[id(self)] = new
        for item in self._items:
            new.append(_copy.deepcopy(item, memo))
        st = self.__getstate__()
        if st:
            new.__setstate__({k: _copy.deepcopy(v, memo) for k, v in st.items()})
        return new

    def __reduce__(self):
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
        if not self._items:
            return
        k = self._items
        size = len(k)
        n = n % size
        if n != 0:
            self._state += 1
            self._items = k[-n:] + k[:-n]

    def __len__(self):
        return len(self._items)

    def __iter__(self):
        return _deque_iterator(self)

    def __reversed__(self):
        return _deque_reverse_iterator(self)

    def reverse(self):
        """Reverse the elements in place.  Returns None (like list.reverse)."""
        self._items.reverse()

    def __getitem__(self, i):
        return self._items[i]

    def __setitem__(self, i, value):
        # Item assignment does not invalidate iterators in CPython, so no
        # _state bump.  Negative / out-of-range handled by the backing list.
        self._items[i] = value

    def __delitem__(self, i):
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
        # CPython deque supports ``deque + deque`` only (result carries self's
        # maxlen); other operand types are a TypeError via NotImplemented.
        if isinstance(other, deque):
            return deque(self._items + other._items, self._maxlen)
        return NotImplemented

    def __iadd__(self, other):
        self.extend(other)
        return self

    def __mul__(self, n):
        if not isinstance(n, int):
            return NotImplemented
        return deque(self._items * n, self._maxlen)

    def __rmul__(self, n):
        return self.__mul__(n)

    def __imul__(self, n):
        if not isinstance(n, int):
            return NotImplemented
        self._state += 1
        newitems = self._items * n
        if self._maxlen is not None and len(newitems) > self._maxlen:
            newitems = newitems[len(newitems) - self._maxlen:]
        self._items = newitems
        return self

    def __lt__(self, other):
        if isinstance(other, deque):
            return self._items < other._items
        return NotImplemented

    def __le__(self, other):
        if isinstance(other, deque):
            return self._items <= other._items
        return NotImplemented

    def __gt__(self, other):
        if isinstance(other, deque):
            return self._items > other._items
        return NotImplemented

    def __ge__(self, other):
        if isinstance(other, deque):
            return self._items >= other._items
        return NotImplemented

    def __eq__(self, other):
        # Element-wise equality between two deques (CPython compares deques
        # like sequences).  Delegating to list == gives Python's identity-
        # before-equality element comparison for free, so a deque containing
        # a non-reflexive element (float('nan'), test.support.NEVER_EQ) still
        # equals a deque built from the same objects (test_contains
        # test_nonreflexive).  Any non-deque operand is NotImplemented so the
        # reflected comparison / identity fallback runs.
        if isinstance(other, deque):
            return self._items == other._items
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
            if self._maxlen is not None:
                return "%s(%r, maxlen=%d)" % (name, self._items, self._maxlen)
            return "%s(%r)" % (name, self._items)
        finally:
            deque._repr_running.pop(id(self), None)


import keyword as _keyword


_TUPLEGETTER_DOCS = {}


def _tuplegetter_doc(index):
    """CPython interns ``f'Alias for field number {index}'`` so that two
    namedtuples built with the same arity SHARE the string object
    (test_collections.TestNamedTuple.test_field_doc_reuse asserts
    ``P.m.__doc__ is Q.o.__doc__``).  Grail has no ``sys.intern``, so the
    strings are cached here instead, which buys the same identity."""
    doc = _TUPLEGETTER_DOCS.get(index)
    if doc is None:
        doc = 'Alias for field number ' + str(index)
        _TUPLEGETTER_DOCS[index] = doc
    return doc


class _tuplegetter:
    """CPython's per-field namedtuple descriptor, in Python.

    ``Point.x`` on the CLASS is the descriptor itself; on an INSTANCE it is
    that instance's tuple slot.  Grail used to have neither -- fields were
    read through a ``__getattr__`` fallback on the instance, which left the
    class with no attribute of that name at all, so ``Point.x`` raised
    AttributeError.  Real code depends on the class attribute existing:
    bleach's vendored urllib.parse writes ``_DefragResultBase.url.__doc__ =
    ...`` at module scope, and that AttributeError was what stopped
    ``import bleach``.

    ``__doc__`` is a plain instance attribute, so it is writable per field
    exactly as upstream's is.  ``__set__`` is spelled out to match CPython's
    read-only descriptor, but note Grail's attribute-STORE path does not
    consult a data descriptor; what actually makes a field read-only on an
    instance is ``_NT.__setattr__`` below."""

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
    """Bound to the two names a namedtuple field can collide with.

    A namedtuple IS a tuple, so ``tuple.index`` and ``tuple.count`` are real
    compiled methods on it -- and ordinary attribute lookup finds a method
    before it reaches the ``__getattr__`` fields are otherwise read through.
    So ``T = namedtuple('T', 'index desc'); T(3, 'x').index`` answered the
    METHOD, not 3.  CPython has no such problem: it binds every field to a
    ``_tuplegetter`` class attribute, which shadows the method by construction.

    The class STATEMENT cannot spell one attribute per field -- the names are
    only known at factory-call time -- so instead the two names that CAN
    collide are bound unconditionally, and this decides per class which of
    the two things the name means.  ``count`` and ``index`` are the whole
    list: tuple has no other public method, and every other name on it starts
    with an underscore, which namedtuple already refuses as a field name.

    The factory now binds a real ``_tuplegetter`` over every field once the
    class exists, so when the name IS a field the descriptor below is
    replaced and CPython's own shadowing applies.  What is left for this to
    do is the other case: answering tuple's method when the name is not a
    field."""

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


def namedtuple(typename, field_names, rename=False, defaults=None, module=None):
    """Lightweight namedtuple factory.  Returns a REAL ``tuple`` subclass
    with named fields, ``_fields``, ``_field_defaults``, ``_make``,
    ``_asdict()`` and ``_replace(**kwargs)`` -- so ``isinstance(nt,
    tuple)`` holds, and equality, ordering and hashing are tuple's own
    rather than hand-written imitations of them.

    ``rename``/``defaults``/``module`` are keyword-only in real CPython
    (a bare ``*`` in the signature) -- Grail's def-codegen doesn't support
    the keyword-only marker (confirmed: ``def f(a, *, b=1)`` mis-binds
    ``b``), so they're ordinary keyword-or-positional parameters here;
    ``namedtuple('NT', fields, True)`` (rename passed positionally) does
    NOT raise TypeError as it does upstream
    (test_collections.TestNamedTuple.test_keyword_only_arguments).

    field_names may be a string ('x y' or 'x,y') or a sequence."""

    if isinstance(field_names, str):
        if ',' in field_names:
            fields = [f.strip() for f in field_names.split(',')]
        else:
            fields = field_names.split()
    else:
        fields = [str(f) for f in field_names]

    typename = str(typename)

    if rename:
        seen = set()
        for index in range(len(fields)):
            name = fields[index]
            if (not name.isidentifier()
                    or _keyword.iskeyword(name)
                    or name.startswith('_')
                    or name in seen):
                fields[index] = '_' + str(index)
            seen.add(name)

    for name in [typename] + fields:
        if not isinstance(name, str):
            raise TypeError('Type names and field names must be strings')
        if not name.isidentifier():
            raise ValueError(
                'Type names and field names must be valid identifiers: '
                + repr(name))
        if _keyword.iskeyword(name):
            raise ValueError(
                'Type names and field names cannot be a keyword: '
                + repr(name))

    seen = set()
    for name in fields:
        if name.startswith('_') and not rename:
            raise ValueError(
                'Field names cannot start with an underscore: '
                + repr(name))
        if name in seen:
            raise ValueError('Encountered duplicate field name: ' + repr(name))
        seen.add(name)

    fields = tuple(fields)

    if defaults is None:
        default_values = ()
    else:
        default_values = tuple(defaults)
    if len(default_values) > len(fields):
        raise TypeError('Got more default values than field names')
    field_defaults = {}
    for i in range(len(default_values)):
        field_defaults[fields[len(fields) - len(default_values) + i]] = default_values[i]

    # The class below is built by this CALL, not by a class statement of the
    # caller's module, so nothing would give it the same identity the next time
    # that module is rebuilt -- and since every install rebuilds deployed modules,
    # every stored instance would be left on a class nothing names (#1802).  The
    # claim keys the very next class created -- _NT -- by the module whose body is
    # running and the typename, the way a module-level class statement is keyed,
    # so a rebuild hands back the class it built before.  Outside a module body
    # (a call at run time) it claims nothing, and the class is new, as in CPython.
    _grail._claim_built_class(typename)

    class _NT(tuple):
        """The instance IS the tuple of its values, exactly as CPython's is.

        It was not always: values used to live in a ``_values`` instVar with
        the sequence protocol spelled out in front of them, because Grail
        could not pipe constructor arguments through to tuple storage when a
        class overrode ``__new__``.  It can now, and the workaround cost
        real conformance -- ``isinstance(nt, tuple)`` was False, which is
        the one thing every consumer of a namedtuple assumes, and it forced
        hand-written ``__eq__``/``__lt__``/``__hash__`` that had to
        re-implement tuple's own rules.  Those are all gone: the base
        supplies them, and supplies them right.
        """

        _fields = fields
        _typename = typename
        _field_defaults = field_defaults
        __match_args__ = fields

        # ``cls, /'': a field may be NAMED cls (or self), and its keyword must
        # reach **kwargs rather than collide with the receiver.
        #
        # This and _make, _replace and __repr__ read the fields the factory
        # was called with, not the class's: CPython generates them from
        # field_names, so a subclass that declares more _fields -- platform's
        # uname_result adds 'processor' -- is still built from the base's.
        def __new__(cls, /, *args, **kwargs):
            nfields = len(fields)
            tname = typename
            if len(args) > nfields:
                raise TypeError(
                    tname + '() takes ' + str(nfields)
                    + ' positional arguments but ' + str(len(args))
                    + ' were given')
            values = list(args)
            for i in range(len(args), nfields):
                name = fields[i]
                if name in kwargs:
                    values.append(kwargs.pop(name))
                elif name in field_defaults:
                    values.append(field_defaults[name])
                else:
                    raise TypeError(
                        tname + '() missing required argument: '
                        + repr(name))
            for name in kwargs:
                if name not in fields:
                    raise TypeError(
                        tname
                        + '() got an unexpected keyword argument: '
                        + repr(name))
                idx = fields.index(name)
                if idx < len(args):
                    raise TypeError(
                        tname
                        + '() got multiple values for argument: '
                        + repr(name))
            return tuple.__new__(cls, values)

        # ``index`` / ``count`` name a FIELD on some namedtuples and tuple's
        # own method on the rest; _NtFieldOrTupleMethod decides which, and
        # falls back to these when the name is not a field.  They are spelled
        # out rather than delegating to ``tuple.index(self, ...)`` only
        # because the descriptor has to hand back something already bound.
        def _nt_tuple_index(self, value, start=0, stop=None):
            size = len(self)
            if stop is None or stop > size:
                stop = size
            for i in range(start, stop):
                if tuple.__getitem__(self, i) == value:
                    return i
            raise ValueError('tuple.index(x): x not in tuple')

        def _nt_tuple_count(self, value):
            found = 0
            for i in range(len(self)):
                if tuple.__getitem__(self, i) == value:
                    found = found + 1
            return found

        index = _NtFieldOrTupleMethod('index')
        count = _NtFieldOrTupleMethod('count')

        def __getattr__(self, name):
            """Field access of last resort.

            Every field is bound to a ``_tuplegetter`` once the factory has
            finished building the class, so ordinary lookup answers first
            and this is now unreachable for a namedtuple the factory made.
            It is kept for a class that grows ``_fields`` afterwards without
            installing the matching descriptors, which nothing in the tree
            does deliberately but which a hand-written subclass may.
            __getattr__ only runs after ordinary lookup has missed, so a
            method or a class attribute still wins."""
            fields = type(self)._fields
            if name in fields:
                return tuple.__getitem__(self, fields.index(name))
            raise AttributeError(
                type(self).__name__ + ' object has no attribute '
                + repr(name))

        def __setattr__(self, name, value):
            if name in type(self)._fields:
                raise AttributeError("can't set attribute " + repr(name))
            object.__setattr__(self, name, value)

        def __delattr__(self, name):
            if name in type(self)._fields:
                raise AttributeError("can't delete attribute " + repr(name))
            object.__delattr__(self, name)

        def _asdict(self):
            # The class's _fields, zipped with the values as iterating gives
            # them, as CPython's is: a subclass with more _fields than values
            # stops at the shorter, and one with its own __iter__ is read
            # through it.
            return dict(zip(self._fields, self))

        def __getnewargs__(self):
            return tuple(self)

        @classmethod
        def _make(cls, iterable):
            """Build a new instance from any iterable of the right length.

            Goes STRAIGHT to tuple storage rather than through ``cls(...)``,
            as CPython's ``_make`` does (it is ``cls._tuple_new(cls,
            iterable)``).  That is what lets ``_replace`` work on a subclass
            whose ``__new__`` takes a different signature -- urllib3's
            ``Url.__new__(cls, scheme=None, auth=None, ...)`` normalises its
            arguments, and re-running it on already-normalised values is
            both wasteful and, for a subclass that validates, wrong."""
            values = list(iterable)
            if len(values) != len(fields):
                raise TypeError(
                    typename + '._make expected ' + str(len(fields))
                    + ' values, got ' + str(len(values))
                )
            return tuple.__new__(cls, values)

        def _replace(self, /, **kwargs):
            extra = [k for k in kwargs if k not in fields]
            if extra:
                raise TypeError('Got unexpected field names: ' + repr(extra))
            values = list(self)
            for k in kwargs:
                values[fields.index(k)] = kwargs[k]
            return type(self)._make(values)

        # Python 3.13's copy.replace() protocol; _replace is its older name
        # and the two are documented to be the same operation.
        def __replace__(self, **kwargs):
            return self._replace(**kwargs)

        def __repr__(self):
            # The class now carries the typename as its own __name__, so a
            # direct namedtuple and a REAL subclass (``class B(A): pass'')
            # are both answered by asking the class.
            parts = []
            for i in range(len(fields)):
                parts.append(
                    fields[i] + '=' + repr(tuple.__getitem__(self, i)))
            return type(self).__name__ + '(' + ', '.join(parts) + ')'

    # Taken by _NT; cleared in case something else was created in its place.
    _grail._claim_built_class(None)

    # Bind each field name to its own descriptor over the tuple slot, which
    # is how CPython does field access and is the only way the name exists as
    # a CLASS attribute -- ``Point.x`` unbound, with its own writable
    # __doc__.  The class STATEMENT above cannot spell these (the names are
    # only known at factory-call time), so they are set afterwards; a
    # descriptor set this way is honoured for both class-level and
    # instance-level reads, and shadows the ``index``/``count`` bindings and
    # the ``__getattr__`` fallback by ordinary lookup order.
    for _idx in range(len(fields)):
        setattr(_NT, fields[_idx], _tuplegetter(_idx, _tuplegetter_doc(_idx)))

    # The class the factory built is named after the typename it was asked
    # for, exactly as CPython's does.  The class STATEMENT above can only be
    # spelled one way, so every namedtuple was called ``_NT'' -- which showed
    # up in repr of subclasses and in error messages, and made the result
    # impossible to pickle, since pickle saves a class by looking its name back
    # up and ``collections._NT'' is not where it lives.
    _NT.__name__ = typename
    _NT.__qualname__ = typename

    # ...and so are its methods, as CPython names them ("Modify function
    # metadata to help with introspection and debugging"): ``P._make'', not
    # the lexical ``namedtuple.<locals>._NT._make'' a def is named by (#2331).
    _grail._methods_named_by_type(_NT)

    # The CALLER's module, as CPython names it (Lib/collections/__init__.py
    # :518-531): sys._getframemodulename(1), else the caller frame's
    # f_globals['__name__'], and an explicit ``module='' wins.  Grail's sys
    # answers both now, so a namedtuple belongs to the module that made it and
    # pickle finds it there by name; it used to be None everywhere, which said
    # "unknown" of every namedtuple.
    #
    # When neither can be read, __module__ is cleared rather than left as the
    # class statement's ``collections'': pickle trusts a string __module__ and
    # would look for ``collections.T'', where None hands the question to
    # whichmodule(), which scans sys.modules for where the class is bound.
    if module is None:
        try:
            module = _sys._getframemodulename(1) or '__main__'
        except AttributeError:
            try:
                module = _sys._getframe(1).f_globals.get('__name__', '__main__')
            except (AttributeError, ValueError):
                pass
    _NT.__module__ = module
    return _NT


class Counter(dict):
    """Dict subclass for counting hashable objects.  Missing keys
    return 0 instead of raising KeyError."""

    def __init__(self, *args, **kwargs):
        super().__init__()
        if len(args) > 1:
            raise TypeError(
                'expected at most 1 arguments, got ' + str(len(args)))
        if args:
            iterable = args[0]
            if iterable is not None:
                self.update(iterable)
        if kwargs:
            self.update(kwargs)

    def __missing__(self, key):
        # dict's own __getitem__ calls this for a missing key, as CPython's
        # does.  Counter defines no __getitem__ of its own: an override costs
        # every c[k] a Python call plus a super() lookup (~31 us, against
        # ~1.5 us for dict's), which bpe_tokeniser pays on every increment.
        return 0

    def __delitem__(self, key):
        """Like dict.__delitem__ but does not raise KeyError for a
        missing key (test_basics: ``del c['c']`` twice in a row)."""
        if key in self:
            super().__delitem__(key)

    def update(self, *args, **kwargs):
        # Real CPython's ``iterable`` parameter is positional-only (``/``),
        # letting ``update(iterable=42)`` land the literal key 'iterable'
        # in **kwds instead of binding the parameter -- Grail's codegen
        # doesn't support ``/``, so this takes the count via *args instead.
        if len(args) > 1:
            raise TypeError(
                'expected at most 1 arguments, got ' + str(len(args)))
        if args:
            iterable = args[0]
            if iterable is not None:
                if isinstance(iterable, dict):
                    if self:
                        for k in iterable:
                            self[k] = self[k] + iterable[k]
                    else:
                        # Fast path when self is empty: a direct set (no
                        # addition) so e.g. Counter(iterable=None) sets the
                        # count to None rather than computing 0 + None.
                        # NOT ``dict.update(self, iterable)`` -- Grail's
                        # dict primitives assume the receiver's own kernel
                        # representation, which a Python-level dict
                        # subclass (Counter) doesn't share, and crash
                        # (MessageNotUnderstood: #associationAt:).
                        for k in iterable:
                            self[k] = iterable[k]
                else:
                    for item in iterable:
                        self[item] = self[item] + 1
        if kwargs:
            self.update(kwargs)

    def subtract(self, *args, **kwargs):
        """Subtract counts from an iterable / mapping.  Both inputs and
        outputs may be zero or negative — unlike ``__sub__`` which
        drops non-positive counts."""
        if len(args) > 1:
            raise TypeError(
                'expected at most 1 arguments, got ' + str(len(args)))
        if args:
            iterable = args[0]
            if iterable is not None:
                if isinstance(iterable, dict):
                    for k in iterable:
                        self[k] = self[k] - iterable[k]
                else:
                    for item in iterable:
                        self[item] = self[item] - 1
        if kwargs:
            self.subtract(kwargs)

    def copy(self):
        """dict.copy() always returns a plain dict, dropping subclass-ness
        (test_copy_subclass expects type(d.copy()) == type(c))."""
        return self.__class__(self)

    __copy__ = copy

    @classmethod
    def fromkeys(cls, iterable, v=None):
        # No equivalent method for counters -- semantics would be ambiguous
        # (Counter.fromkeys('aaabbc', v=2)?).  Zero is already the default
        # lookup value; use Counter(set(iterable)) for all-ones.
        raise NotImplementedError(
            'Counter.fromkeys() is undefined.  Use Counter(iterable) instead.')

    def most_common(self, n=None):
        # list.sort(key=...) varargs is missing in Grail; do a simple
        # selection-sort on count descending (fine for the small Counter
        # sizes Werkzeug / itsdangerous see).  Tuple-swap with subscript
        # targets isn't supported in codegen either, so swap via a temp.
        pairs = list(self.items())
        size = len(pairs)
        for i in range(size):
            best = i
            for j in range(i + 1, size):
                if pairs[j][1] > pairs[best][1]:
                    best = j
            if best != i:
                tmp = pairs[i]
                pairs[i] = pairs[best]
                pairs[best] = tmp
        if n is None:
            return pairs
        return pairs[:n]

    def total(self):
        result = 0
        for v in self.values():
            result = result + v
        return result

    def elements(self):
        result = []
        for k in self:
            for _ in range(self[k]):
                result.append(k)
        return result

    # Arithmetic operators — Counter algebra per CPython.  ``+'' / ``-''
    # drop zero and negative counts from the result; ``&'' / ``|'' do
    # not (they produce element-wise min / max regardless of sign).

    def __add__(self, other):
        result = Counter()
        for k in self:
            v = self[k] + other[k]
            if v > 0:
                result[k] = v
        for k in other:
            if k not in self:
                v = other[k]
                if v > 0:
                    result[k] = v
        return result

    def __sub__(self, other):
        result = Counter()
        for k in self:
            v = self[k] - other[k]
            if v > 0:
                result[k] = v
        for k in other:
            if k not in self:
                v = other[k]
                if v < 0:
                    result[k] = 0 - v
        return result

    def __and__(self, other):
        # element-wise min, drop zero/negative
        result = Counter()
        for k in self:
            if k in other:
                a = self[k]
                b = other[k]
                v = a if a < b else b
                if v > 0:
                    result[k] = v
        return result

    def __or__(self, other):
        # element-wise max, drop zero/negative
        result = Counter()
        for k in self:
            a = self[k]
            b = other[k]
            v = a if a > b else b
            if v > 0:
                result[k] = v
        for k in other:
            if k not in self:
                v = other[k]
                if v > 0:
                    result[k] = v
        return result

    def __pos__(self):
        """Adds an empty counter, stripping negative and zero counts."""
        return self + Counter()

    def __neg__(self):
        """Subtracts from an empty counter, stripping positive and zero
        counts and flipping the sign on negative counts."""
        return Counter() - self

    def _keep_positive(self):
        nonpositive = [k for k in self if not self[k] > 0]
        for k in nonpositive:
            del self[k]
        return self

    def __iadd__(self, other):
        for k in other:
            self[k] = self[k] + other[k]
        return self._keep_positive()

    def __isub__(self, other):
        for k in other:
            self[k] = self[k] - other[k]
        return self._keep_positive()

    def __ior__(self, other):
        for k in other:
            other_count = other[k]
            if other_count > self[k]:
                self[k] = other_count
        return self._keep_positive()

    def __iand__(self, other):
        for k in list(self):
            other_count = other[k]
            if other_count < self[k]:
                self[k] = other_count
        return self._keep_positive()

    # Multiset comparisons — every element's count in ``self`` compares to
    # its count in ``other`` (missing keys read as 0 via __getitem__), per
    # CPython's Counter.  NOT the same as dict equality: zero/absent counts
    # compare equal, so Counter(a=1, b=0) == Counter(a=1).
    def __eq__(self, other):
        if not isinstance(other, Counter):
            return NotImplemented
        for k in self:
            if self[k] != other[k]:
                return False
        for k in other:
            if self[k] != other[k]:
                return False
        return True

    def __ne__(self, other):
        result = self.__eq__(other)
        if result is NotImplemented:
            return result
        return not result

    def __le__(self, other):
        if not isinstance(other, Counter):
            return NotImplemented
        for k in self:
            if self[k] > other[k]:
                return False
        for k in other:
            if self[k] > other[k]:
                return False
        return True

    def __lt__(self, other):
        if not isinstance(other, Counter):
            return NotImplemented
        return self.__le__(other) and self != other

    def __ge__(self, other):
        if not isinstance(other, Counter):
            return NotImplemented
        for k in self:
            if self[k] < other[k]:
                return False
        for k in other:
            if self[k] < other[k]:
                return False
        return True

    def __gt__(self, other):
        if not isinstance(other, Counter):
            return NotImplemented
        return self.__ge__(other) and self != other

    def __repr__(self):
        if not self:
            return self.__class__.__name__ + '()'
        try:
            items = self.most_common()
        except TypeError:
            items = list(self.items())
        return self.__class__.__name__ + '(' + repr(dict(items)) + ')'


class ChainMap(MutableMapping):
    """View over a sequence of mappings; reads consult them in order,
    writes target the first mapping."""

    def __init__(self, *maps):
        if not maps:
            self.maps = [{}]
        else:
            self.maps = list(maps)

    def __getitem__(self, key):
        for m in self.maps:
            if key in m:
                return m[key]
        return self.__missing__(key)

    def __missing__(self, key):
        raise KeyError(key)

    def __repr__(self):
        return (self.__class__.__name__ + '('
                + ', '.join([repr(m) for m in self.maps]) + ')')

    def __setitem__(self, key, value):
        self.maps[0][key] = value

    def __delitem__(self, key):
        if key not in self.maps[0]:
            raise KeyError(key)
        del self.maps[0][key]

    def __contains__(self, key):
        for m in self.maps:
            if key in m:
                return True
        return False

    def __len__(self):
        keys = set()
        for m in self.maps:
            for k in m:
                keys.add(k)
        return len(keys)

    def __iter__(self):
        # Combined order matches a series of dict updates from LAST map to
        # FIRST (not first-map-first) -- build a plain dict by updating
        # with each map in reverse, so an earlier map's keys/positions win
        # (dict.update reordering rules), matching CPython's actual
        # ChainMap.__iter__ (test_collections.TestChainMap.test_ordering /
        # test_order_preservation).
        d = {}
        for m in reversed(self.maps):
            d.update(dict.fromkeys(m))
        return iter(d)

    def get(self, key, default=None):
        for m in self.maps:
            if key in m:
                return m[key]
        return default

    def keys(self):
        return list(iter(self))

    def values(self):
        return [self[k] for k in self]

    def items(self):
        return [(k, self[k]) for k in self]

    def new_child(self, m=None, **kwargs):
        if m is None:
            m = kwargs
        elif kwargs:
            m.update(kwargs)
        child = self.__class__()
        # Replace the auto-created empty dict with our prepended view.
        child.maps = [m]
        for old in self.maps:
            child.maps.append(old)
        return child

    def copy(self):
        """New ChainMap or subclass with a new copy of maps[0] and
        refs to maps[1:]."""
        return self.__class__(self.maps[0].copy(), *self.maps[1:])

    __copy__ = copy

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
        for mapping in reversed(self.maps):
            m.update(mapping)
        return self.__class__(m)

    def __ior__(self, other):
        self.maps[0].update(other)
        return self

    # CPython exposes ``parents'' as a property; Grail's property
    # codegen on a class-body method is incomplete, so expose it as a
    # plain unary method.  Returns a fresh ChainMap over self.maps[1:]
    # (drops the first / writable map).
    def parents(self):
        result = ChainMap()
        result.maps = list(self.maps[1:])
        if not result.maps:
            result.maps = [{}]
        return result

    def pop(self, key, *args):
        """Pop from the first map; KeyError if absent.  Optional default
        suppresses the KeyError."""
        if key in self.maps[0]:
            v = self.maps[0][key]
            del self.maps[0][key]
            return v
        if args:
            return args[0]
        raise KeyError(key)

    def popitem(self):
        """Pop an arbitrary (key, value) pair from the first map.
        Raises KeyError if the first map is empty."""
        if not self.maps[0]:
            raise KeyError('No keys found in the first mapping.')
        # dict.popitem returns the last-inserted pair (LIFO since 3.7);
        # rely on the first map's own popitem.
        return self.maps[0].popitem()

    def clear(self):
        """Clear only the first map — other maps in the chain are
        untouched, mirroring CPython semantics."""
        self.maps[0].clear()


__all__ = [
    'defaultdict', 'OrderedDict', 'deque', 'namedtuple',
    'Counter', 'ChainMap',
]


class UserList:
    """List wrapper with .data — subclassed by django.utils.datastructures
    and forms.utils.ErrorList."""
    __class_getitem__ = classmethod(type(list[int]))  # types.GenericAlias, as CPython's

    def __init__(self, initlist=None):
        self.data = []
        if initlist is not None:
            if isinstance(initlist, UserList):
                self.data[:] = initlist.data[:]
            else:
                self.data[:] = list(initlist)

    def __repr__(self):
        return repr(self.data)

    def __contains__(self, item):
        return item in self.data

    def __len__(self):
        return len(self.data)

    def __getitem__(self, i):
        if isinstance(i, slice):
            result = self.__class__()
            result.data = self.data[i]
            return result
        return self.data[i]

    def __setitem__(self, i, item):
        self.data[i] = item

    def __delitem__(self, i):
        del self.data[i]

    def __iter__(self):
        # Iterate THROUGH __getitem__ (like CPython's Sequence mixin, which
        # UserList inherits) rather than over self.data directly, so a
        # subclass overriding __getitem__ is honoured by iteration
        # (test_userlist test_getitemoverwriteiter).
        i = 0
        try:
            while True:
                v = self[i]
                yield v
                i += 1
        except IndexError:
            return

    def __reversed__(self):
        # Grail's reversed() builtin prefers __reversed__ and otherwise falls
        # back to the env-0 #reverseDo:, which a UserList does not understand.
        return reversed(self.data)

    def __eq__(self, other):
        return self.data == self.__cast(other)

    def __lt__(self, other):
        return self.data < self.__cast(other)

    def __le__(self, other):
        return self.data <= self.__cast(other)

    def __gt__(self, other):
        return self.data > self.__cast(other)

    def __ge__(self, other):
        return self.data >= self.__cast(other)

    def __cast(self, other):
        return other.data if isinstance(other, UserList) else other

    def __add__(self, other):
        result = self.__class__()
        if isinstance(other, UserList):
            result.data = self.data + other.data
        else:
            result.data = self.data + list(other)
        return result

    def __radd__(self, other):
        # Reached when ``other + self`` and other (list/str/tuple/an iterator)
        # does not know how to add a UserList, so Python tries the reflected
        # form here (test_userlist test_mixed_add).
        result = self.__class__()
        if isinstance(other, UserList):
            result.data = other.data + self.data
        else:
            result.data = list(other) + self.data
        return result

    def __iadd__(self, other):
        # In place: keep object identity (``u += x; u is u2``) — test_iadd /
        # test_mixed_iadd assert the augmented target is the same object.
        if isinstance(other, UserList):
            self.data += other.data
        else:
            self.data += list(other)
        return self

    def __mul__(self, n):
        result = self.__class__()
        result.data = self.data * n
        return result

    def __rmul__(self, n):
        return self.__mul__(n)

    def __imul__(self, n):
        """``ul *= n`` mutates IN PLACE and answers self, as CPython's UserList
        does.  Without it, ``*=`` fell back to __mul__ and rebound the name to a
        new object, so ``id(ul)`` changed -- which list_tests' test_imul asserts
        it must not.  That test passed only by luck, when the discarded object's
        recycled identityHash happened to match the new one."""
        self.data *= n
        return self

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
        result = self.__class__()
        result.data = list(self.data)
        return result

    def __copy__(self):
        # Unlike ``.copy()'' above, ``copy.copy()'' must carry over ANY
        # instance attribute the caller added (test_collections'
        # TestUserObjects._copy_test sets ``obj.test`` and expects the
        # copy to keep it), not just ``.data''.
        inst = self.__class__()
        inst.__dict__.update(self.__dict__)
        inst.data = list(self.data)
        return inst

    def count(self, item):
        return self.data.count(item)

    def index(self, item, *args):
        return self.data.index(item, *args)

    def reverse(self):
        self.data.reverse()

    def sort(self, *args, **kwds):
        self.data.sort(*args, **kwds)

    def extend(self, other):
        if isinstance(other, UserList):
            self.data.extend(other.data)
        else:
            self.data.extend(other)


class UserDict:
    """Dict wrapper with .data."""
    __class_getitem__ = classmethod(type(list[int]))  # types.GenericAlias, as CPython's

    # Upstream's UserDict subclasses MutableMapping and inherits this marker
    # from Mapping; Grail's is standalone, so it has to say so itself.  ``None''
    # means "not reversible" -- without it reversed(UserDict(...)) fell through
    # to the SEQUENCE protocol, which __len__ and __getitem__ make it look like,
    # and asked for key 1: ``KeyError: 1'' where CPython raises ``TypeError:
    # 'UserDict' object is not reversible''.
    __reversed__ = None

    def __init__(self, dict=None, /, **kwargs):
        # ``/`` makes self and dict POSITIONAL-ONLY, as upstream.  Without it,
        # UserDict(dict=42) and UserDict(self=42) bound the parameters instead
        # of becoming data keys -- so ``UserDict(dict=[('one', 1)])`` built
        # {'one': 1} rather than {'dict': [('one', 1)]}, and UserDict(self=42)
        # silently produced an empty mapping (test_userdict test_init /
        # test_update / test_all).  Any name is a legal dict key, which is
        # exactly why upstream fences the parameters off.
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

    def __contains__(self, key):
        return key in self.data

    def __repr__(self):
        return repr(self.data)

    def __eq__(self, other):
        # CPython's UserDict inherits Mapping.__eq__
        # (``isinstance(other, Mapping) and dict(self) == dict(other)``); this
        # simplified stand-in has no ABC base, so compare .data directly.  A
        # UserDict compares equal to a plain dict with the same items
        # (test_dict test_fromkeys: mydict.__new__ returns a UserDict).
        if isinstance(other, UserDict):
            return self.data == other.data
        return self.data == other

    def __ne__(self, other):
        result = self.__eq__(other)
        if result is NotImplemented:
            return result
        return not result

    __hash__ = None  # mappings are unhashable, as in CPython

    def get(self, key, default=None):
        if key in self.data:
            return self.data[key]
        return default

    def keys(self):
        return self.data.keys()

    def values(self):
        return self.data.values()

    def items(self):
        return self.data.items()

    def update(self, other=None, /, **kwargs):
        # ``/`` for the same reason as __init__: upstream's MutableMapping.update
        # is ``update(self, other=(), /, **kwds)'', so d.update(self=42) and
        # d.update(other=42) set DATA keys (test_userdict test_update).
        if other is not None:
            if hasattr(other, "keys"):
                for k in other.keys():
                    self.data[k] = other[k]
            else:
                for k, v in other:
                    self.data[k] = v
        for k, v in kwargs.items():
            self.data[k] = v

    def setdefault(self, key, default=None):
        if key in self.data:
            return self.data[key]
        self.data[key] = default
        return default

    # PEP 584 dict union.  ``|`` builds a NEW mapping of the LEFT operand's
    # class (so UserDict | UserDictSubclass is a UserDict), while ``|=`` updates
    # in place and returns self.  NotImplemented for anything that is neither a
    # UserDict nor a dict, which is what lets the reflected __ror__ run and keeps
    # ``dict | UserDict`` answering a UserDict (test_userdict test_mixed_or /
    # test_mixed_ior).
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

    def pop(self, key, *args):
        return self.data.pop(key, *args)

    def popitem(self):
        return self.data.popitem()

    def clear(self):
        self.data.clear()

    def copy(self):
        result = self.__class__()
        result.data = dict(self.data)
        return result

    def __copy__(self):
        # See UserList.__copy__: must carry over ad-hoc instance attrs too.
        inst = self.__class__()
        inst.__dict__.update(self.__dict__)
        inst.data = dict(self.data)
        return inst

    @classmethod
    def fromkeys(cls, iterable, value=None):
        d = cls()
        for key in iterable:
            d[key] = value
        return d


class UserString:
    """String wrapper with .data -- CPython's full UserString.

    A plain class registered as a Sequence (below) rather than a Sequence
    subclass, like UserList and UserDict here; every method the Sequence
    mixin would add (index, count, __iter__ via __getitem__, reversed)
    is either defined below or reached through the sequence protocol."""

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


Sequence.register(UserString)
# CPython registers deque with MutableSequence (Lib/collections/__init__.py:49)
# and defines UserList and UserDict as MutableSequence and MutableMapping
# subclasses.  Registering gives the same isinstance and issubclass answers --
# which a sequence or mapping pattern asks -- without changing their MRO.
MutableSequence.register(deque)
MutableSequence.register(UserList)
MutableMapping.register(UserDict)


def _count_elements(mapping, iterable):
    # CPython's C-accelerated Counter helper; pure-Python equivalent.
    for elem in iterable:
        mapping[elem] = mapping.get(elem, 0) + 1
