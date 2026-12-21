"""_blake2b provides BLAKE2b for hashlib
"""

# Grail's _blake2: CPython's Modules/blake2module.c (3.14.8), ported to
# Python.  CPython computes BLAKE2 with HACL*; this is RFC 7693's algorithm
# written out, with the whole parameter block of the BLAKE2 specification
# (section 2.5): salt, personalization, and the tree-hashing fields.  The
# arguments are checked in the C's order and with its messages.
#
# GemStone's OpenSSL has BLAKE2b-512 and BLAKE2s-256, but not the parameter
# block, so hashlib.py's rule holds here as in CPython: blake2b and blake2s
# come from this module, never from _hashlib.

from _struct import pack as _pack, unpack as _unpack

_GIL_MINSIZE = 2048

BLAKE2B_SALT_SIZE = 16
BLAKE2B_PERSON_SIZE = 16
BLAKE2B_MAX_KEY_SIZE = 64
BLAKE2B_MAX_DIGEST_SIZE = 64
BLAKE2S_SALT_SIZE = 8
BLAKE2S_PERSON_SIZE = 8
BLAKE2S_MAX_KEY_SIZE = 32
BLAKE2S_MAX_DIGEST_SIZE = 32

_INT_MIN = -2**31
_INT_MAX = 2**31 - 1

_NULL = object()   # an argument that was not given

# Looked up once: reading object.__new__ costs more than calling it (#2809).
_new_object = object.__new__

# RFC 7693 section 2.7: the message schedule, one permutation per round.
_SIGMA = (
    (0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15),
    (14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3),
    (11, 8, 12, 0, 5, 2, 15, 13, 10, 14, 3, 6, 7, 1, 9, 4),
    (7, 9, 3, 1, 13, 12, 11, 14, 2, 6, 5, 10, 4, 0, 15, 8),
    (9, 0, 5, 7, 2, 4, 10, 15, 14, 1, 11, 12, 6, 8, 3, 13),
    (2, 12, 6, 10, 0, 11, 8, 3, 4, 13, 7, 5, 15, 14, 1, 9),
    (12, 5, 1, 15, 14, 13, 4, 10, 0, 7, 6, 3, 9, 2, 8, 11),
    (13, 11, 7, 14, 12, 1, 3, 9, 5, 0, 15, 4, 8, 6, 2, 10),
    (6, 15, 14, 9, 11, 3, 0, 8, 12, 2, 13, 7, 1, 4, 10, 5),
    (10, 2, 8, 4, 7, 6, 1, 5, 15, 11, 9, 14, 3, 12, 13, 0),
)

# Each variant's constants (RFC 7693 sections 2.1, 2.6 and 3.1): the name, the
# word size in bits, the block size, the most digest / key / salt / person
# bytes, the struct format of a block's words and of the state, the rotations,
# the rounds' schedules, and the IV.
_B = ('blake2b', 64, 128, 64, 64, 16, 16, '<16Q', '<8Q', (32, 24, 16, 63),
      _SIGMA + _SIGMA[:2],
      (0x6A09E667F3BCC908, 0xBB67AE8584CAA73B, 0x3C6EF372FE94F82B,
       0xA54FF53A5F1D36F1, 0x510E527FADE682D1, 0x9B05688C2B3E6C1F,
       0x1F83D9ABFB41BD6B, 0x5BE0CD19137E2179))
_S = ('blake2s', 32, 64, 32, 32, 8, 8, '<16I', '<8I', (16, 12, 8, 7),
      _SIGMA,
      (0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
       0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19))


def _compress(variant, h, block, t, last, last_node):
    """RFC 7693's F: the state h after compressing one block, t bytes in."""
    wbits = variant[1]
    mask = (1 << wbits) - 1
    r1, r2, r3, r4 = variant[9]
    l1 = wbits - r1
    l2 = wbits - r2
    l3 = wbits - r3
    l4 = wbits - r4
    m = _unpack(variant[7], block)
    v0, v1, v2, v3, v4, v5, v6, v7 = h
    v8, v9, v10, v11, v12, v13, v14, v15 = variant[11]
    v12 ^= t & mask
    v13 ^= (t >> wbits) & mask
    if last:
        v14 ^= mask
        if last_node:
            v15 ^= mask
    for s in variant[10]:
        # G(v0, v4, v8, v12)
        v0 = (v0 + v4 + m[s[0]]) & mask
        x = v12 ^ v0
        v12 = ((x >> r1) | (x << l1)) & mask
        v8 = (v8 + v12) & mask
        x = v4 ^ v8
        v4 = ((x >> r2) | (x << l2)) & mask
        v0 = (v0 + v4 + m[s[1]]) & mask
        x = v12 ^ v0
        v12 = ((x >> r3) | (x << l3)) & mask
        v8 = (v8 + v12) & mask
        x = v4 ^ v8
        v4 = ((x >> r4) | (x << l4)) & mask
        # G(v1, v5, v9, v13)
        v1 = (v1 + v5 + m[s[2]]) & mask
        x = v13 ^ v1
        v13 = ((x >> r1) | (x << l1)) & mask
        v9 = (v9 + v13) & mask
        x = v5 ^ v9
        v5 = ((x >> r2) | (x << l2)) & mask
        v1 = (v1 + v5 + m[s[3]]) & mask
        x = v13 ^ v1
        v13 = ((x >> r3) | (x << l3)) & mask
        v9 = (v9 + v13) & mask
        x = v5 ^ v9
        v5 = ((x >> r4) | (x << l4)) & mask
        # G(v2, v6, v10, v14)
        v2 = (v2 + v6 + m[s[4]]) & mask
        x = v14 ^ v2
        v14 = ((x >> r1) | (x << l1)) & mask
        v10 = (v10 + v14) & mask
        x = v6 ^ v10
        v6 = ((x >> r2) | (x << l2)) & mask
        v2 = (v2 + v6 + m[s[5]]) & mask
        x = v14 ^ v2
        v14 = ((x >> r3) | (x << l3)) & mask
        v10 = (v10 + v14) & mask
        x = v6 ^ v10
        v6 = ((x >> r4) | (x << l4)) & mask
        # G(v3, v7, v11, v15)
        v3 = (v3 + v7 + m[s[6]]) & mask
        x = v15 ^ v3
        v15 = ((x >> r1) | (x << l1)) & mask
        v11 = (v11 + v15) & mask
        x = v7 ^ v11
        v7 = ((x >> r2) | (x << l2)) & mask
        v3 = (v3 + v7 + m[s[7]]) & mask
        x = v15 ^ v3
        v15 = ((x >> r3) | (x << l3)) & mask
        v11 = (v11 + v15) & mask
        x = v7 ^ v11
        v7 = ((x >> r4) | (x << l4)) & mask
        # G(v0, v5, v10, v15)
        v0 = (v0 + v5 + m[s[8]]) & mask
        x = v15 ^ v0
        v15 = ((x >> r1) | (x << l1)) & mask
        v10 = (v10 + v15) & mask
        x = v5 ^ v10
        v5 = ((x >> r2) | (x << l2)) & mask
        v0 = (v0 + v5 + m[s[9]]) & mask
        x = v15 ^ v0
        v15 = ((x >> r3) | (x << l3)) & mask
        v10 = (v10 + v15) & mask
        x = v5 ^ v10
        v5 = ((x >> r4) | (x << l4)) & mask
        # G(v1, v6, v11, v12)
        v1 = (v1 + v6 + m[s[10]]) & mask
        x = v12 ^ v1
        v12 = ((x >> r1) | (x << l1)) & mask
        v11 = (v11 + v12) & mask
        x = v6 ^ v11
        v6 = ((x >> r2) | (x << l2)) & mask
        v1 = (v1 + v6 + m[s[11]]) & mask
        x = v12 ^ v1
        v12 = ((x >> r3) | (x << l3)) & mask
        v11 = (v11 + v12) & mask
        x = v6 ^ v11
        v6 = ((x >> r4) | (x << l4)) & mask
        # G(v2, v7, v8, v13)
        v2 = (v2 + v7 + m[s[12]]) & mask
        x = v13 ^ v2
        v13 = ((x >> r1) | (x << l1)) & mask
        v8 = (v8 + v13) & mask
        x = v7 ^ v8
        v7 = ((x >> r2) | (x << l2)) & mask
        v2 = (v2 + v7 + m[s[13]]) & mask
        x = v13 ^ v2
        v13 = ((x >> r3) | (x << l3)) & mask
        v8 = (v8 + v13) & mask
        x = v7 ^ v8
        v7 = ((x >> r4) | (x << l4)) & mask
        # G(v3, v4, v9, v14)
        v3 = (v3 + v4 + m[s[14]]) & mask
        x = v14 ^ v3
        v14 = ((x >> r1) | (x << l1)) & mask
        v9 = (v9 + v14) & mask
        x = v4 ^ v9
        v4 = ((x >> r2) | (x << l2)) & mask
        v3 = (v3 + v4 + m[s[15]]) & mask
        x = v14 ^ v3
        v14 = ((x >> r3) | (x << l3)) & mask
        v9 = (v9 + v14) & mask
        x = v4 ^ v9
        v4 = ((x >> r4) | (x << l4)) & mask
    h0, h1, h2, h3, h4, h5, h6, h7 = h
    return (h0 ^ v0 ^ v8, h1 ^ v1 ^ v9, h2 ^ v2 ^ v10, h3 ^ v3 ^ v11,
            h4 ^ v4 ^ v12, h5 ^ v5 ^ v13, h6 ^ v6 ^ v14, h7 ^ v7 ^ v15)


# ------------------------------------------------------------ arguments

def _hash_data(obj):
    """GET_BUFFER_VIEW_OR_ERROUT: obj's bytes, for hashing."""
    if type(obj) is bytes:
        return obj
    if isinstance(obj, str):
        raise TypeError('Strings must be encoded before hashing')
    try:
        view = memoryview(obj)
    except TypeError:
        raise TypeError('object supporting the buffer API required') from None
    if view.ndim > 1:
        raise BufferError('Buffer must be single dimension')
    return view.tobytes()


def _buffer_arg(obj):
    """A Py_buffer parameter: obj's bytes, or PyObject_GetBuffer's error."""
    if type(obj) is bytes:
        return obj
    if not isinstance(obj, str):
        try:
            return memoryview(obj).tobytes()
        except TypeError:
            pass
    raise TypeError("a bytes-like object is required, not '%s'"
                    % type(obj).__name__)


def _as_index(obj):
    if isinstance(obj, int):
        return int(obj)
    index = getattr(type(obj), '__index__', None)
    if index is None or isinstance(obj, float):
        raise TypeError("'%s' object cannot be interpreted as an integer"
                        % type(obj).__name__)
    return index(obj)


def _int_arg(obj):
    """clinic's int converter (PyLong_AsInt)."""
    value = _as_index(obj)
    if not _INT_MIN <= value <= _INT_MAX:
        raise OverflowError('Python int too large to convert to C int')
    return value


def _unsigned_arg(obj, ctype, bits):
    """clinic's unsigned_long / unsigned_long_long converters."""
    value = _as_index(obj)
    if value < 0:
        raise ValueError('Cannot convert negative int')
    if value >> bits:
        raise OverflowError('Python int too large for C %s' % ctype)
    return value


_KEYWORDS = frozenset(('data', 'digest_size', 'key', 'salt', 'person',
                       'fanout', 'depth', 'leaf_size', 'node_offset',
                       'node_depth', 'inner_size', 'last_node',
                       'usedforsecurity', 'string'))


def _new(cls, variant, args, kwargs):
    """py_blake2b_new / py_blake2s_new, then py_blake2b_or_s_new.

    The keywords are read one by one rather than gathered into a dict of
    defaults, and nothing here is a generator expression: in Grail each of
    those costs more than the rest of the constructor together."""
    (name, wbits, block_size, max_digest, max_key, salt_size, person_size,
     _, _, _, _, iv) = variant

    # Argument Clinic's parsing of (data=b'', *, digest_size, ...): a value
    # given by name and by position first, then an unknown keyword.
    if len(args) > 1:
        raise TypeError('%s() takes at most 1 positional argument (%d given)'
                        % (name, len(args)))
    data = args[0] if args else _NULL
    string = _NULL
    digest_size = max_digest
    key = salt = person = b''
    fanout = depth = 1
    leaf_size = node_offset = node_depth = inner_size = last_node = 0
    if kwargs:
        if args and 'data' in kwargs:
            raise TypeError("argument for %s() given by name ('data') and "
                            "position (1)" % name)
        for k in kwargs:
            if k not in _KEYWORDS:
                raise TypeError('%s() got an unexpected keyword argument %r'
                                % (name, k))
        # The conversions, in the order of the parameters.
        get = kwargs.get
        data = get('data', data)
        v = get('digest_size', _NULL)
        if v is not _NULL:
            digest_size = _int_arg(v)
        v = get('key', _NULL)
        if v is not _NULL:
            key = _buffer_arg(v)
        v = get('salt', _NULL)
        if v is not _NULL:
            salt = _buffer_arg(v)
        v = get('person', _NULL)
        if v is not _NULL:
            person = _buffer_arg(v)
        v = get('fanout', _NULL)
        if v is not _NULL:
            fanout = _int_arg(v)
        v = get('depth', _NULL)
        if v is not _NULL:
            depth = _int_arg(v)
        v = get('leaf_size', _NULL)
        if v is not _NULL:
            leaf_size = _unsigned_arg(v, 'unsigned long', 64)
        v = get('node_offset', _NULL)
        if v is not _NULL:
            node_offset = _unsigned_arg(v, 'unsigned long long', 64)
        v = get('node_depth', _NULL)
        if v is not _NULL:
            node_depth = _int_arg(v)
        v = get('inner_size', _NULL)
        if v is not _NULL:
            inner_size = _int_arg(v)
        v = get('last_node', _NULL)
        if v is not _NULL:
            last_node = 1 if v else 0
        v = get('usedforsecurity', _NULL)
        if v is not _NULL:
            v = 1 if v else 0
        string = get('string', _NULL)

    # _Py_hashlib_data_argument()
    if string is not _NULL:
        if data is not _NULL:
            raise TypeError("'data' and 'string' are mutually exclusive and "
                            "support for 'string' keyword parameter is "
                            "slated for removal in a future version.")
        data = string

    if not 0 < digest_size <= max_digest:
        raise ValueError('digest_size for %s must be between 1 and %d bytes, '
                         'here it is %d'
                         % ('Blake2b' if wbits == 64 else 'Blake2s',
                            max_digest, digest_size))
    if len(salt) > salt_size:
        raise ValueError('maximum salt length is %d bytes' % salt_size)
    if len(person) > person_size:
        raise ValueError('maximum person length is %d bytes' % person_size)
    if not 0 <= fanout <= 255:
        raise ValueError('fanout must be between 0 and 255')
    if not 0 < depth <= 255:
        raise ValueError('depth must be between 1 and 255')
    if leaf_size > 0xFFFFFFFF:
        raise OverflowError('leaf_size is too large')
    if wbits == 32 and node_offset > 0xFFFFFFFFFFFF:
        raise OverflowError('node_offset is too large')
    if not 0 <= node_depth <= 255:
        raise ValueError('node_depth must be between 0 and 255')
    if not 0 <= inner_size <= max_digest:
        raise ValueError('inner_size must be between 0 and is %d' % max_digest)
    if len(key) > max_key:
        raise ValueError('maximum key length is %d bytes' % max_key)

    # The parameter block (BLAKE2 specification, section 2.8) as the eight
    # little-endian words that are xored into the IV.
    p0 = digest_size | len(key) << 8 | fanout << 16 | depth << 24
    salt = int.from_bytes(salt, 'little') if salt else 0
    person = int.from_bytes(person, 'little') if person else 0
    if wbits == 64:
        mask = 0xFFFFFFFFFFFFFFFF
        p0 |= leaf_size << 32
        p1 = node_offset
        p2 = node_depth | inner_size << 8
        p3 = 0
    else:
        mask = 0xFFFFFFFF
        p1 = leaf_size
        p2 = node_offset & mask
        p3 = node_offset >> 32 | node_depth << 16 | inner_size << 24
    h = (iv[0] ^ p0, iv[1] ^ p1, iv[2] ^ p2, iv[3] ^ p3,
         iv[4] ^ (salt & mask), iv[5] ^ (salt >> wbits),
         iv[6] ^ (person & mask), iv[7] ^ (person >> wbits))

    self = _new_object(cls)
    # The key is the first block of the message, padded (RFC 7693 3.3).
    self._setup(variant, h, 0, key + bytes(block_size - len(key)) if key
                else b'', last_node, digest_size)
    if data is not _NULL:
        self._update(_hash_data(data))
    return self


class _ImmutableType(type):
    """Py_TPFLAGS_IMMUTABLETYPE, without Py_TPFLAGS_BASETYPE: blake2b and
    blake2s refuse new attributes and subclasses.  Only once the module is
    built, because Grail's class creation stores into the class it builds
    (#2807).  type_setattro words a delete as a set."""

    def __new__(mcls, name, bases, namespace, **kwargs):
        for base in bases:
            if base in _final_types:
                raise TypeError("type '%s.%s' is not an acceptable base type"
                                % (base.__module__, base.__qualname__))
        return super().__new__(mcls, name, bases, namespace, **kwargs)

    def __setattr__(cls, name, value):
        if cls in _final_types:
            raise TypeError(f"cannot set {name!r} attribute of immutable "
                            f"type '{cls.__module__}.{cls.__qualname__}'")
        type.__setattr__(cls, name, value)

    def __delattr__(cls, name):
        if cls in _final_types:
            raise TypeError(f"cannot set {name!r} attribute of immutable "
                            f"type '{cls.__module__}.{cls.__qualname__}'")
        type.__delattr__(cls, name)


_final_types = set()


class _Blake2(metaclass=_ImmutableType):
    """The state and methods blake2b and blake2s share: CPython's single
    Blake2Object, whose two types differ only in their constants."""

    __slots__ = ('_variant', '_h', '_t', '_buf', '_last_node', '_digest_size')

    def _setup(self, variant, h, t, buf, last_node, digest_size):
        # The stores are made here, by a method of the class, because Grail
        # stores into a receiver's slots far faster than into another
        # object's (an outside store goes through the generic setattr).
        self._variant = variant
        self._h = h
        self._t = t
        self._buf = buf
        self._last_node = last_node
        self._digest_size = digest_size

    def _update(self, data):
        buf = self._buf
        n = len(data)
        if not n:
            return
        block_size = self._variant[2]
        if len(buf) + n <= block_size:
            self._buf = buf + data
            return
        # A block is compressed only once more data follows it: the last one
        # is compressed by _final, flagged as the last.
        variant = self._variant
        h = self._h
        t = self._t
        offset = 0
        if buf:
            offset = block_size - len(buf)
            t += block_size
            h = _compress(variant, h, buf + data[:offset], t, False, False)
        while n - offset > block_size:
            t += block_size
            h = _compress(variant, h, data[offset:offset + block_size], t,
                          False, False)
            offset += block_size
        self._h = h
        self._t = t
        self._buf = data[offset:]

    def _final(self):
        variant = self._variant
        buf = self._buf
        h = _compress(variant, self._h,
                      buf + bytes(variant[2] - len(buf)),
                      self._t + len(buf), True, self._last_node)
        return _pack(variant[8], *h)[:self._digest_size]

    def copy(self):
        """Return a copy of the hash object."""
        cpy = _new_object(type(self))
        cpy._setup(self._variant, self._h, self._t, self._buf,
                   self._last_node, self._digest_size)
        return cpy

    def digest(self):
        """Return the digest value as a bytes object."""
        return self._final()

    def hexdigest(self):
        """Return the digest value as a string of hexadecimal digits."""
        return self._final().hex()

    def update(self, data, /):
        """Update this hash object's state with the provided bytes-like object."""
        self._update(_hash_data(data))

    @property
    def block_size(self):
        return self._variant[2]

    @property
    def digest_size(self):
        return self._digest_size

    @property
    def name(self):
        return self._variant[0]

    # pickle and copy fail in object.__reduce_ex__, which names the type
    # with its module; copyreg's protocol 0-1 __reduce__, without.
    def __reduce__(self):
        raise TypeError("cannot pickle '%s' object" % type(self).__name__)

    def __reduce_ex__(self, protocol):
        if protocol < 2:
            self.__reduce__()
        raise TypeError("cannot pickle '%s.%s' object"
                        % (type(self).__module__, type(self).__qualname__))


class blake2b(_Blake2):
    """Return a new BLAKE2b hash object."""

    __slots__ = ()

    SALT_SIZE = BLAKE2B_SALT_SIZE
    PERSON_SIZE = BLAKE2B_PERSON_SIZE
    MAX_KEY_SIZE = BLAKE2B_MAX_KEY_SIZE
    MAX_DIGEST_SIZE = BLAKE2B_MAX_DIGEST_SIZE

    def __new__(cls, *args, **kwargs):
        return _new(cls, _B, args, kwargs)


class blake2s(_Blake2):
    """Return a new BLAKE2s hash object."""

    __slots__ = ()

    SALT_SIZE = BLAKE2S_SALT_SIZE
    PERSON_SIZE = BLAKE2S_PERSON_SIZE
    MAX_KEY_SIZE = BLAKE2S_MAX_KEY_SIZE
    MAX_DIGEST_SIZE = BLAKE2S_MAX_DIGEST_SIZE

    def __new__(cls, *args, **kwargs):
        return _new(cls, _S, args, kwargs)


_final_types.update((_Blake2, blake2b, blake2s))
