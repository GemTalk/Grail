"""This module defines an object type which can efficiently represent
an array of basic values: characters, integers, floating-point
numbers.  Arrays are sequence types and behave very much like lists,
except that the type of objects stored in them is constrained.
"""

# GRAIL: a port of CPython 3.14.8's Modules/arraymodule.c: the same type
# codes, item conversions, operations, pickling and messages.
#
# The items live in a bytearray in the machine's layout (little-endian,
# 64-bit: 'l' and 'L' are 8 bytes, 'u' is a 4-byte wchar_t), so tobytes(),
# frombytes(), fromfile() and tofile() move bytes and nothing else, and a
# memoryview of an array is a view of that same bytearray: writes through it
# are writes to the array.
#
# Reads go through a memoryview cast to the item format, kept until the
# array is next resized, because one is ~0.9us an item where struct is ~10.
# Grail's memoryview casts only the integer formats, so 'f' and 'd' read
# through struct.  'u' and 'w' read through an 'I' view and chr().
#
# Buffer exports (PEP 688).  CPython refuses to resize an array while a view
# of it is alive.  __buffer__ registers the view it answers with
# grail._export_while_reachable, so the bytearray refuses to resize while
# the view is unreleased and something still reaches it -- the question
# CPython answers with a refcount, answered here by a collection at the next
# resize.  A view released (``with memoryview(a)'', or by whatever took it)
# ends the export at once.  The bytearray's BufferError is reworded as the
# array's.
#
# A view of an 'f' or 'd' array has format 'B', and of a 'u' or 'w' array
# 'I': Grail's memoryview has no 'f', 'd', 'u' or 'w' format (#2816).
#
# The class is defined as _array and aliased: a top-level class named the
# same as its module (array.array) collides in Grail's symbol resolution --
# the module class and the user class are both named #array and attribute
# reads pick the wrong one.  The alias stores the class in the module's
# dynamic-instVar slot, which attribute reads consult first.

import struct as _struct
import grail as _grail

typecodes = 'bBuwhHiIlLqQfd'

_RESIZE_MESSAGE = 'cannot resize an array that is exporting buffers'
_LONG_MIN = -(1 << 63)
_LONG_MAX = (1 << 63) - 1
_ULONG_MAX = (1 << 64) - 1
_FLOAT_MAX_BITS = 0x7F7FFFFF


def _int_arg(v):
    """An item for an integer type code, as PyArg_Parse's integer formats
    take one: an int, or an object with __index__."""
    if type(v) is int:
        return v
    if isinstance(v, int):
        return int(v)
    index = getattr(type(v), '__index__', None)
    if index is None:
        raise TypeError("'%s' object cannot be interpreted as an integer"
                        % type(v).__name__)
    result = index(v)
    if not isinstance(result, int):
        raise TypeError('__index__ returned non-int (type %s)'
                        % type(result).__name__)
    return int(result)


def _as_long(v):
    x = _int_arg(v)
    if x < _LONG_MIN or x > _LONG_MAX:
        raise OverflowError('Python int too large to convert to C long')
    return x


def _conv_b(v):
    x = _as_long(v)
    if x < -32768:
        raise OverflowError('signed short integer is less than minimum')
    if x > 32767:
        raise OverflowError('signed short integer is greater than maximum')
    if x < -128:
        raise OverflowError('signed char is less than minimum')
    if x > 127:
        raise OverflowError('signed char is greater than maximum')
    return x


def _conv_B(v):
    x = _as_long(v)
    if x < 0:
        raise OverflowError('unsigned byte integer is less than minimum')
    if x > 255:
        raise OverflowError('unsigned byte integer is greater than maximum')
    return x


def _conv_h(v):
    x = _as_long(v)
    if x < -32768:
        raise OverflowError('signed short integer is less than minimum')
    if x > 32767:
        raise OverflowError('signed short integer is greater than maximum')
    return x


def _conv_i(v):
    x = _as_long(v)
    if x < -2147483648:
        raise OverflowError('signed integer is less than minimum')
    if x > 2147483647:
        raise OverflowError('signed integer is greater than maximum')
    return x


def _conv_H(v):
    x = _conv_i(v)
    if x < 0:
        raise OverflowError('unsigned short is less than minimum')
    if x > 65535:
        raise OverflowError('unsigned short is greater than maximum')
    return x


def _as_unsigned_long(v):
    x = _int_arg(v)
    if x < 0:
        raise OverflowError("can't convert negative value to unsigned int")
    if x > _ULONG_MAX:
        raise OverflowError('Python int too large to convert to C unsigned long')
    return x


def _conv_I(v):
    x = _as_unsigned_long(v)
    if x > 4294967295:
        raise OverflowError('unsigned int is greater than maximum')
    return x


def _conv_q(v):
    x = _int_arg(v)
    if x < _LONG_MIN or x > _LONG_MAX:
        raise OverflowError('int too big to convert')
    return x


def _conv_Q(v):
    x = _int_arg(v)
    if x < 0:
        raise OverflowError("can't convert negative int to unsigned")
    if x > _ULONG_MAX:
        raise OverflowError('int too big to convert')
    return x


def _conv_d(v):
    """PyFloat_AsDouble: a float, or an object with __float__ or
    __index__."""
    if type(v) is float:
        return v
    if isinstance(v, (str, bytes, bytearray)) or not (
            hasattr(type(v), '__float__') or hasattr(type(v), '__index__')):
        raise TypeError('must be real number, not %s' % type(v).__name__)
    return float(v)


def _conv_f(v):
    """A double rounded to a C float, as ``(float) x'' rounds it: to the
    nearest float, and to an infinity past the largest."""
    x = _conv_d(v)
    try:
        return _struct.unpack('<f', _struct.pack('<f', x))[0]
    except OverflowError:
        return float('inf') if x > 0 else float('-inf')


def _conv_u(v):
    """A one-character str, as an ordinal."""
    if not isinstance(v, str):
        raise TypeError('array item must be a unicode character, not %s'
                        % type(v).__name__)
    if len(v) != 1:
        raise TypeError('array item must be a unicode character, '
                        'not a string of length %d' % len(v))
    return ord(v)


# typecode -> (typecode, itemsize, struct code, cast format or None,
#              converter, unicode?, integer?, signed?)
_DESCR = {
    'b': ('b', 1, 'b', 'b', _conv_b, False, True, True),
    'B': ('B', 1, 'B', 'B', _conv_B, False, True, False),
    'u': ('u', 4, 'I', 'I', _conv_u, True, False, False),
    'w': ('w', 4, 'I', 'I', _conv_u, True, False, False),
    'h': ('h', 2, 'h', 'h', _conv_h, False, True, True),
    'H': ('H', 2, 'H', 'H', _conv_H, False, True, False),
    'i': ('i', 4, 'i', 'i', _conv_i, False, True, True),
    'I': ('I', 4, 'I', 'I', _conv_I, False, True, False),
    'l': ('l', 8, 'q', 'l', _as_long, False, True, True),
    'L': ('L', 8, 'Q', 'L', _as_unsigned_long, False, True, False),
    'q': ('q', 8, 'q', 'q', _conv_q, False, True, True),
    'Q': ('Q', 8, 'Q', 'Q', _conv_Q, False, True, False),
    'f': ('f', 4, 'f', None, _conv_f, False, False, False),
    'd': ('d', 8, 'd', None, _conv_d, False, False, False),
}

# The unsigned struct code of each item size: moving items without reading
# them (slices, reverse, byteswap) keeps every bit, a NaN's payload included.
_RAW = {1: 'B', 2: 'H', 4: 'I', 8: 'Q'}

# Machine format codes (enum machine_format_code), for pickling.
_MFORMAT = {
    'b': 1, 'B': 0, 'u': 20, 'w': 20, 'h': 4, 'H': 2, 'i': 8, 'I': 6,
    'l': 12, 'L': 10, 'q': 12, 'Q': 10, 'f': 14, 'd': 16,
}
# code -> (size, signed, big-endian)
_MFORMAT_DESCR = (
    (1, False, False), (1, True, False),
    (2, False, False), (2, False, True), (2, True, False), (2, True, True),
    (4, False, False), (4, False, True), (4, True, False), (4, True, True),
    (8, False, False), (8, False, True), (8, True, False), (8, True, True),
    (4, False, False), (4, False, True), (8, False, False), (8, False, True),
    (4, False, False), (4, False, True), (8, False, False), (8, False, True),
)

_new_object = object.__new__
_NULL = object()


def _ssize_arg(v):
    """A Py_ssize_t argument: an int or an object with __index__."""
    x = _int_arg(v)
    if x < _LONG_MIN or x > _LONG_MAX:
        raise OverflowError('Python int too large to convert to C ssize_t')
    return x


def _slice_index(v):
    if isinstance(v, int):
        return int(v)
    if not hasattr(type(v), '__index__'):
        raise TypeError('slice indices must be integers or have an '
                        '__index__ method')
    return _int_arg(v)


def _seq_index(i, what):
    """An index for __getitem__ and friends, or None for a slice."""
    if type(i) is int:
        return i
    if isinstance(i, slice):
        return None
    if isinstance(i, int) or hasattr(type(i), '__index__'):
        x = _int_arg(i)
        if x < _LONG_MIN or x > _LONG_MAX:
            raise IndexError("cannot fit 'int' into an index-sized integer")
        return x
    raise TypeError('array indices must be integers')


def _repeat_count(n):
    if isinstance(n, int):
        return int(n)
    if not hasattr(type(n), '__index__'):
        raise TypeError("can't multiply sequence by non-int of type '%s'"
                        % type(n).__name__)
    return _int_arg(n)


def _new_array(descr, data):
    """An array.array (never a subclass, as CPython's slices are) of
    descr's type holding data, a bytearray it takes over."""
    a = _new_object(_array)
    a._setup(descr, data)
    return a


class _array:
    """array(typecode [, initializer]) -> array

    Return a new array whose items are restricted by typecode, and
    initialized from the optional initializer value, which must be a list,
    string or iterable over elements of the appropriate type.

    Arrays represent basic values and behave very much like lists, except
    the type of objects stored in them is constrained. The type is specified
    at object creation time by using a type code, which is a single character.
    The following type codes are defined:

        Type code   C Type             Minimum size in bytes
        'b'         signed integer     1
        'B'         unsigned integer   1
        'u'         Unicode character  2 (see note)
        'w'         Py_UCS4            4
        'h'         signed integer     2
        'H'         unsigned integer   2
        'i'         signed integer     2
        'I'         unsigned integer   2
        'l'         signed integer     4
        'L'         unsigned integer   4
        'q'         signed integer     8 (see note)
        'Q'         unsigned integer   8 (see note)
        'f'         floating-point     4
        'd'         floating-point     8

    NOTE: The 'u' typecode corresponds to Python's unicode character. On
    narrow builds this is 2-bytes on wide builds this is 4-bytes.

    NOTE: The 'q' and 'Q' type codes are only available if the platform
    C compiler used to build Python supports 'long long', or, on Windows,
    '__int64'.

    Methods:

    append() -- append a new item to the end of the array
    buffer_info() -- return information giving the current memory info
    byteswap() -- byteswap all the items of the array
    count() -- return number of occurrences of an object
    extend() -- extend array by appending multiple elements from an iterable
    fromfile() -- read items from a file object
    fromlist() -- append items from the list
    frombytes() -- append items from the string
    index() -- return index of first occurrence of an object
    insert() -- insert a new item into the array at a provided position
    pop() -- remove and return item (default last)
    remove() -- remove first occurrence of an object
    reverse() -- reverse the order of the items in the array
    tofile() -- write all items to a file object
    tolist() -- return the array converted to an ordinary list
    tobytes() -- return the array converted to a string

    Attributes:

    typecode -- the typecode character used to create the array
    itemsize -- the length in bytes of one array item
    """

    __slots__ = ('_d', '_b', '_v', '_miss', '__weakref__')

    __class_getitem__ = classmethod(type(list[int]))  # types.GenericAlias
    __hash__ = None

    def __new__(cls, *args, **kwargs):
        if kwargs and (cls is _array or cls.__init__ is _array.__init__):
            raise TypeError('array.array() takes no keyword arguments')
        n = len(args)
        if n == 0:
            raise TypeError('array() takes at least 1 argument (0 given)')
        if n > 2:
            raise TypeError('array() takes at most 2 arguments (%d given)' % n)
        c = args[0]
        if not isinstance(c, str):
            raise TypeError('array() argument 1 must be a unicode character, '
                            'not %s' % type(c).__name__)
        if len(c) != 1:
            raise TypeError('array() argument 1 must be a unicode character, '
                            'not a string of length %d' % len(c))
        initial = args[1] if n == 2 else _NULL
        if c == 'u':
            import warnings
            warnings.warn("The 'u' type code is deprecated and will be "
                          "removed in Python 3.16", DeprecationWarning,
                          stacklevel=2)
        is_unicode = c == 'u' or c == 'w'
        if initial is not _NULL and not is_unicode:
            if isinstance(initial, str):
                raise TypeError("cannot use a str to initialize an array "
                                "with typecode '%s'" % c)
            if isinstance(initial, _array) and initial._d[5]:
                raise TypeError("cannot use a unicode array to initialize "
                                "an array with typecode '%s'" % c)
        it = None
        if initial is not _NULL and not (
                isinstance(initial, (list, tuple, bytes, bytearray))
                or (is_unicode and isinstance(initial, str))
                or (isinstance(initial, _array) and initial._d[0] == c)):
            it = iter(initial)
            initial = _NULL
        descr = _DESCR.get(c)
        if descr is None:
            raise ValueError('bad typecode (must be b, B, u, w, h, H, i, I, '
                             'l, L, q, Q, f or d)')
        self = _new_object(cls)
        self._setup(descr, bytearray())
        if initial is _NULL:
            pass
        elif isinstance(initial, (list, tuple)):
            if initial:
                self._b += self._pack_items(list(initial))
        elif isinstance(initial, (bytes, bytearray)):
            self.frombytes(initial)
        elif isinstance(initial, str):
            self.fromunicode(initial)
        else:
            self._b += initial._b
        if it is not None:
            for v in it:
                self.append(v)
        return self

    def __init__(self, *args, **kwargs):
        pass

    def _setup(self, descr, data):
        self._d = descr
        self._b = data
        self._v = None
        self._miss = False

    # -- items ----------------------------------------------------------

    def _pack_items(self, items):
        """The bytes of items, converted as setitem converts each; nothing
        is stored if one fails."""
        d = self._d
        conv = d[4]
        values = [conv(v) for v in items]
        return _struct.pack('<%d%s' % (len(values), d[2]), *values)

    def _values(self):
        """Every item, as tolist() answers them."""
        d = self._d
        b = self._b
        n = len(b) // d[1]
        values = _struct.unpack('<%d%s' % (n, d[2]), b)
        if d[5]:
            return [chr(c) for c in values]
        return list(values)

    def _raw(self):
        """Every item's bits, as unsigned ints of the item's size."""
        d = self._d
        n = len(self._b) // d[1]
        return list(_struct.unpack('<%d%s' % (n, _RAW[d[1]]), self._b))

    def _set_raw(self, raw):
        d = self._d
        data = _struct.pack('<%d%s' % (len(raw), _RAW[d[1]]), *raw)
        self._replace(0, len(self._b), data)

    def _item(self, i):
        """Item i, 0 <= i < len."""
        v = self._v
        d = self._d
        if v is None:
            if d[3] is None or not self._miss:
                # One read after a resize goes through struct; the second
                # builds the view, which costs ~37us and pays from then on.
                self._miss = d[3] is not None
                x = _struct.unpack_from('<' + d[2], self._b, i * d[1])[0]
                return chr(x) if d[5] else x
            v = self._v = memoryview(self._b).cast(d[3])
        return chr(v[i]) if d[5] else v[i]

    def _store(self, i, x):
        """Store x, already converted, as item i."""
        d = self._d
        if d[0] == 'B':
            self._b[i] = x
        elif d[0] == 'b':
            self._b[i] = x & 0xFF
        else:
            _struct.pack_into('<' + d[2], self._b, i * d[1], x)

    def _resized(self):
        self._v = None
        self._miss = False

    def _replace(self, start, stop, data):
        """self._b[start:stop] = data, with the array's BufferError."""
        self._v = None
        self._miss = False
        try:
            self._b[start:stop] = data
        except BufferError:
            raise BufferError(_RESIZE_MESSAGE) from None

    def _check_resizable(self):
        """BufferError unless the array may change size: what CPython
        checks even for a change of no items (array_ass_subscr)."""
        try:
            self._b.append(0)
        except BufferError:
            raise BufferError(_RESIZE_MESSAGE) from None
        del self._b[-1]
        self._resized()

    # -- attributes -----------------------------------------------------

    @property
    def typecode(self):
        """the typecode character used to create the array"""
        return self._d[0]

    @property
    def itemsize(self):
        """the size, in bytes, of one array item"""
        return self._d[1]

    # -- sequence -------------------------------------------------------

    def __len__(self):
        return len(self._b) // self._d[1]

    def __getitem__(self, i):
        k = _seq_index(i, 'index')
        n = len(self._b) // self._d[1]
        if k is not None:
            if k < 0:
                k += n
            if k < 0 or k >= n:
                raise IndexError('array index out of range')
            return self._item(k)
        start, stop, step = i.indices(n)
        sz = self._d[1]
        if step == 1:
            if stop <= start:
                return _new_array(self._d, bytearray())
            return _new_array(self._d, self._b[start * sz:stop * sz])
        raw = self._raw()[i]
        if not raw:
            return _new_array(self._d, bytearray())
        return _new_array(self._d, bytearray(
            _struct.pack('<%d%s' % (len(raw), _RAW[sz]), *raw)))

    def __setitem__(self, i, value):
        k = _seq_index(i, 'index')
        if k is not None:
            n = len(self._b) // self._d[1]
            if k < 0:
                k += n
            if k < 0 or k >= n:
                raise IndexError('array assignment index out of range')
            x = self._d[4](value)
            # CHECK_ARRAY_BOUNDS: the conversion (an __index__ or
            # __float__) may have shrunk the array.
            if k >= len(self._b) // self._d[1]:
                raise IndexError('array assignment index out of range')
            self._store(k, x)
            return
        self._assign_slice(i, value)

    def __delitem__(self, i):
        k = _seq_index(i, 'index')
        if k is not None:
            n = len(self._b) // self._d[1]
            if k < 0:
                k += n
            if k < 0 or k >= n:
                raise IndexError('array assignment index out of range')
            sz = self._d[1]
            self._replace(k * sz, (k + 1) * sz, b'')
            return
        self._assign_slice(i, _NULL)

    def _assign_slice(self, s, value):
        """array_ass_subscr for a slice; value _NULL deletes."""
        d = self._d
        sz = d[1]
        n = len(self._b) // sz
        start, stop, step = s.indices(n)
        slicelength = len(range(start, stop, step))
        if value is _NULL:
            other = None
            needed = 0
        elif isinstance(value, _array):
            if value is self:
                value = self[:]
            if value._d[0] != d[0]:
                raise TypeError('bad argument type for built-in operation')
            other = value
            needed = len(value._b) // sz
        else:
            raise TypeError('can only assign array (not "%s") to array slice'
                            % type(value).__name__)
        if (step > 0 and stop < start) or (step < 0 and stop > start):
            stop = start
        if needed == 0 and slicelength == 0:
            self._check_resizable()
            return
        if step == 1:
            self._replace(start * sz, stop * sz,
                          other._b if other is not None else b'')
            return
        raw = self._raw()
        if needed == 0:
            del raw[s]
            self._set_raw(raw)
            return
        if needed != slicelength:
            raise ValueError('attempt to assign array of size %d to extended '
                             'slice of size %d' % (needed, slicelength))
        raw[s] = other._raw()
        self._set_raw(raw)

    def __contains__(self, v):
        for x in self._values():
            if x == v:
                return True
        return False

    def __iter__(self):
        it = _new_object(arrayiterator)
        it._setup(self)
        return it

    # -- operators ------------------------------------------------------

    def __add__(self, other):
        if not isinstance(other, _array):
            raise TypeError('can only append array (not "%s") to array'
                            % type(other).__name__)
        if other._d[0] != self._d[0]:
            raise TypeError('bad argument type for built-in operation')
        return _new_array(self._d, self._b + other._b)

    def __iadd__(self, other):
        if not isinstance(other, _array):
            raise TypeError('can only extend array with array (not "%s")'
                            % type(other).__name__)
        self._extend_array(other)
        return self

    def __mul__(self, n):
        n = _repeat_count(n)
        if n <= 0 or not self._b:
            return _new_array(self._d, bytearray())
        return _new_array(self._d, self._b * n)

    __rmul__ = __mul__

    def __imul__(self, n):
        n = _repeat_count(n)
        if self._b and n != 1:
            if n <= 0:
                self._replace(0, len(self._b), b'')
            else:
                self._replace(len(self._b), len(self._b), self._b * (n - 1))
        return self

    def _compare(self, other, op):
        """array_richcompare: answers for EQ/NE as soon as the lengths
        differ; otherwise the first unequal pair decides, by op itself."""
        if not isinstance(other, _array):
            return NotImplemented
        n = len(self)
        m = len(other)
        if n != m and (op == 2 or op == 3):
            return op == 3
        if self._d[0] == other._d[0] and self._d[6]:
            a = self._values()
            b = other._values()
            if op == 0:
                return a < b
            if op == 1:
                return a <= b
            if op == 2:
                return a == b
            if op == 3:
                return a != b
            if op == 4:
                return a > b
            return a >= b
        a = self._values()
        b = other._values()
        i = 0
        k = min(n, m)
        while i < k:
            if not (a[i] == b[i]):
                break
            i += 1
        else:
            if op == 0:
                return n < m
            if op == 1:
                return n <= m
            if op == 2:
                return True
            if op == 3:
                return False
            if op == 4:
                return n > m
            return n >= m
        if op == 2:
            return False
        if op == 3:
            return True
        x = a[i]
        y = b[i]
        if op == 0:
            return x < y
        if op == 1:
            return x <= y
        if op == 4:
            return x > y
        return x >= y

    def __lt__(self, other):
        return self._compare(other, 0)

    def __le__(self, other):
        return self._compare(other, 1)

    def __eq__(self, other):
        return self._compare(other, 2)

    def __ne__(self, other):
        return self._compare(other, 3)

    def __gt__(self, other):
        return self._compare(other, 4)

    def __ge__(self, other):
        return self._compare(other, 5)

    def __repr__(self):
        name = type(self).__name__
        if not self._b:
            return "%s('%s')" % (name, self._d[0])
        if self._d[5]:
            return "%s('%s', %r)" % (name, self._d[0], self.tounicode())
        return "%s('%s', %r)" % (name, self._d[0], self._values())

    # -- buffer protocol (PEP 688) --------------------------------------

    def __buffer__(self, flags):
        view = memoryview(self._b)
        d = self._d
        if d[3] is not None:
            view = view.cast(d[3])
        _grail._export_while_reachable(view)
        return view

    def __release_buffer__(self, view):
        view.release()

    # -- methods --------------------------------------------------------

    def append(self, v):
        """Append new value v to the end of the array."""
        d = self._d
        x = d[4](v)
        self._v = None
        self._miss = False
        try:
            if d[0] == 'B':
                self._b.append(x)
            else:
                self._b += _struct.pack('<' + d[2], x)
        except BufferError:
            raise BufferError(_RESIZE_MESSAGE) from None

    def buffer_info(self):
        """Return a tuple (address, length) giving the current memory address and the length in items of the buffer used to hold array's contents.

The length should be multiplied by the itemsize attribute to
calculate the buffer length in bytes."""
        return (id(self._b), len(self._b) // self._d[1])

    def byteswap(self):
        """Byteswap all items of the array.

If the items in the array are not 1, 2, 4, or 8 bytes in size,
RuntimeError is raised."""
        sz = self._d[1]
        if sz == 1 or not self._b:
            return None
        n = len(self._b) // sz
        raw = _struct.unpack('<%d%s' % (n, _RAW[sz]), self._b)
        self._b[:] = _struct.pack('>%d%s' % (n, _RAW[sz]), *raw)
        return None

    def clear(self):
        """Remove all items from the array."""
        if self._b:
            self._replace(0, len(self._b), b'')

    def __copy__(self):
        """Return a copy of the array."""
        return _new_array(self._d, bytearray(self._b))

    def __deepcopy__(self, unused):
        """Return a copy of the array."""
        return _new_array(self._d, bytearray(self._b))

    def count(self, v):
        """Return number of occurrences of v in the array."""
        n = 0
        for x in self._values():
            if x == v:
                n += 1
        return n

    def extend(self, bb):
        """Append items to the end of the array."""
        if isinstance(bb, _array):
            self._extend_array(bb)
            return None
        for v in bb:
            self.append(v)
        return None

    def _extend_array(self, other):
        if other._d[0] != self._d[0]:
            raise TypeError('can only extend with array of same kind')
        data = bytes(other._b) if other is self else other._b
        n = len(self._b)
        self._replace(n, n, data)

    def frombytes(self, buffer):
        """Appends items from the string, interpreting it as an array of machine values, as if it had been read from a file using the fromfile() method."""
        if isinstance(buffer, (bytes, bytearray)):
            data = buffer
        else:
            if isinstance(buffer, str):
                raise TypeError("a bytes-like object is required, not 'str'")
            try:
                view = memoryview(buffer)
            except TypeError:
                raise TypeError("a bytes-like object is required, not '%s'"
                                % type(buffer).__name__) from None
            try:
                if view.itemsize != 1:
                    raise TypeError('a bytes-like object is required')
                data = view.tobytes()
            finally:
                view.release()
        sz = self._d[1]
        if len(data) % sz:
            raise ValueError('bytes length not a multiple of item size')
        if data:
            n = len(self._b)
            self._replace(n, n, data)
        return None

    def fromfile(self, f, n):
        """Read n objects from the file object f and append them to the end of the array."""
        n = _ssize_arg(n)
        if n < 0:
            raise ValueError('negative count')
        nbytes = n * self._d[1]
        b = f.read(nbytes)
        if not isinstance(b, bytes):
            raise TypeError("read() didn't return bytes")
        self.frombytes(b)
        if len(b) != nbytes:
            raise EOFError("read() didn't return enough bytes")
        return None

    def fromlist(self, list_):
        """Append items to array from list."""
        if not isinstance(list_, list):
            raise TypeError('arg must be list')
        if list_:
            data = self._pack_items(list_)
            n = len(self._b)
            self._replace(n, n, data)
        return None

    def fromunicode(self, ustr):
        """Extends this array with data from the unicode string ustr.

The array must be a unicode type array; otherwise a ValueError is
raised.  Use array.frombytes(ustr.encode(...)) to append Unicode
data to an array of some other type."""
        if not isinstance(ustr, str):
            raise TypeError('fromunicode() argument must be str, not %s'
                            % type(ustr).__name__)
        if not self._d[5]:
            raise ValueError("fromunicode() may only be called on unicode "
                             "type arrays ('u' or 'w')")
        if ustr:
            codes = [ord(c) for c in ustr]
            data = _struct.pack('<%dI' % len(codes), *codes)
            n = len(self._b)
            self._replace(n, n, data)
        return None

    def index(self, v, start=0, stop=_LONG_MAX):
        """Return index of first occurrence of v in the array.

Raise ValueError if the value is not present."""
        start = _slice_index(start)
        stop = _slice_index(stop)
        values = self._values()
        n = len(values)
        if start < 0:
            start += n
            if start < 0:
                start = 0
        if stop < 0:
            stop += n
        i = start
        while i < stop and i < n:
            if values[i] == v:
                return i
            i += 1
        raise ValueError('array.index(x): x not in array')

    def insert(self, i, v):
        """Insert a new item v into the array before position i."""
        i = _ssize_arg(i)
        d = self._d
        x = d[4](v)
        n = len(self._b) // d[1]
        if i < 0:
            i += n
            if i < 0:
                i = 0
        if i > n:
            i = n
        at = i * d[1]
        self._replace(at, at, _struct.pack('<' + d[2], x))
        return None

    def pop(self, i=-1):
        """Return the i-th element and delete it from the array.

i defaults to -1."""
        i = _ssize_arg(i)
        sz = self._d[1]
        n = len(self._b) // sz
        if n == 0:
            raise IndexError('pop from empty array')
        if i < 0:
            i += n
        if i < 0 or i >= n:
            raise IndexError('pop index out of range')
        v = self._item(i)
        self._replace(i * sz, (i + 1) * sz, b'')
        return v

    def __reduce_ex__(self, value):
        """Return state information for pickling."""
        if not isinstance(value, int):
            raise TypeError('__reduce_ex__ argument should be an integer')
        try:
            state = self.__dict__
        except AttributeError:
            state = None
        tc = self._d[0]
        if value < 3:
            return (type(self), (tc, self.tolist()), state)
        return (_array_reconstructor,
                (type(self), tc, _MFORMAT[tc], bytes(self._b)), state)

    def remove(self, v):
        """Remove the first occurrence of v in the array."""
        i = 0
        for x in self._values():
            if x == v:
                sz = self._d[1]
                self._replace(i * sz, (i + 1) * sz, b'')
                return None
            i += 1
        raise ValueError('array.remove(x): x not in array')

    def reverse(self):
        """Reverse the order of the items in the array."""
        if len(self._b) > self._d[1]:
            raw = self._raw()
            raw.reverse()
            sz = self._d[1]
            self._b[:] = _struct.pack('<%d%s' % (len(raw), _RAW[sz]), *raw)
        return None

    def __sizeof__(self):
        """Size of the array in memory, in bytes."""
        return 64 + len(self._b)

    def tobytes(self):
        """Convert the array to an array of machine values and return the bytes representation."""
        return bytes(self._b)

    def tofile(self, f):
        """Write all items (as machine values) to the file object f."""
        b = self._b
        block = 64 * 1024
        i = 0
        n = len(b)
        while i < n:
            f.write(bytes(b[i:i + block]))
            i += block
        return None

    def tolist(self):
        """Convert array to an ordinary list with the same items."""
        return self._values()

    def tounicode(self):
        """Extends this array with data from the unicode string ustr.

Convert the array to a unicode string.  The array must be a unicode
type array; otherwise a ValueError is raised.  Use
array.tobytes().decode() to obtain a unicode string from an array of
some other type."""
        if not self._d[5]:
            raise ValueError("tounicode() may only be called on unicode type "
                             "arrays ('u' or 'w')")
        return ''.join(self._values())




class arrayiterator:
    __slots__ = ('_a', '_i')

    def __new__(cls, *args, **kwargs):
        raise TypeError("cannot create 'array.arrayiterator' instances")

    def _setup(self, a):
        self._a = a
        self._i = 0

    def __iter__(self):
        return self

    def __next__(self):
        a = self._a
        if a is None:
            raise StopIteration
        i = self._i
        if i < len(a._b) // a._d[1]:
            self._i = i + 1
            return a._item(i)
        self._a = None
        raise StopIteration

    def __reduce__(self):
        """Return state information for pickling."""
        if self._a is None:
            return (iter, ((),))
        return (iter, (self._a,), self._i)

    def __setstate__(self, state):
        """Set state information for unpickling."""
        index = _ssize_arg(state)
        a = self._a
        if a is not None:
            n = len(a._b) // a._d[1]
            if index < 0:
                index = 0
            elif index > n:
                index = n
            self._i = index
        return None


def _array_reconstructor(arraytype, typecode, mformat_code, items, /):
    """Internal. Used for pickling support."""
    if not isinstance(typecode, str):
        raise TypeError('_array_reconstructor(): argument 2 must be a unicode '
                        'character, not %s' % type(typecode).__name__)
    if len(typecode) != 1:
        raise TypeError('_array_reconstructor(): argument 2 must be a unicode '
                        'character, not a string of length %d' % len(typecode))
    mformat_code = _int_arg(mformat_code)
    if not isinstance(arraytype, type):
        raise TypeError('first argument must be a type object, not %s'
                        % type(arraytype).__name__)
    if not issubclass(arraytype, _array):
        raise TypeError('%s is not a subtype of array.array'
                        % arraytype.__name__)
    if typecode not in _DESCR:
        raise ValueError('second argument must be a valid type code')
    if mformat_code < 0 or mformat_code > 21:
        raise ValueError('third argument must be a valid machine format code.')
    if not isinstance(items, bytes):
        raise TypeError('fourth argument should be bytes, not %s'
                        % type(items).__name__)
    if mformat_code == _MFORMAT[typecode]:
        return _array.__new__(arraytype, typecode, items)
    size, signed, big = _MFORMAT_DESCR[mformat_code]
    if len(items) % size:
        raise ValueError('string length not a multiple of item size')
    count = len(items) // size
    order = '>' if big else '<'
    if mformat_code in (14, 15):
        converted = list(_struct.unpack('%s%df' % (order, count), items))
    elif mformat_code in (16, 17):
        converted = list(_struct.unpack('%s%dd' % (order, count), items))
    elif mformat_code in (18, 19):
        converted = items.decode('utf-16-be' if big else 'utf-16-le')
    elif mformat_code in (20, 21):
        converted = items.decode('utf-32-be' if big else 'utf-32-le')
    else:
        # The LAST integer type code of this size and signedness, as the C
        # loop leaves it: 'q' over 'l', 'Q' over 'L'.
        for code in 'bBhHiIlLqQ':
            descr = _DESCR[code]
            if descr[1] == size and descr[7] == signed:
                typecode = code
        endian = 'big' if big else 'little'
        converted = [int.from_bytes(items[i * size:(i + 1) * size], endian,
                                    signed=signed)
                     for i in range(count)]
    return _array.__new__(arraytype, typecode, converted)


# The class cannot be DEFINED as ``array'' (see the note at the top), but it
# can be NAMED so: type(x).__name__ is what code dispatches on -- reprlib
# looks up ``repr_'' + the type name.
_array.__name__ = 'array'
_array.__qualname__ = 'array'
# ...and so are its methods: ``array.append'', as CPython's method descriptors
# are named, not the lexical ``_array.append'' a def is named by (#2331).
_grail._methods_named_by_type(_array)
array = _array
ArrayType = _array

# Modules/arraymodule.c registers the type with
# collections.abc.MutableSequence when the module loads, so an array is a
# Sequence to isinstance and to a sequence pattern.
import _collections_abc
_collections_abc.MutableSequence.register(_array)
del _collections_abc
