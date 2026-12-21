"""What Grail's _md5, _sha1, _sha2 and _sha3 share.

CPython builds those four modules from HACL* (Modules/md5module.c,
sha1module.c, sha2module.c and sha3module.c, 3.14.8), beside _hashlib, so that
hashlib works without OpenSSL.  GemStone always has OpenSSL, so in Grail each
of their objects holds a _hashlib.HASH and answers for it: the digests are
OpenSSL's, and the types, names, attributes and messages are the modules' own.
In particular an object of theirs is not a _hashlib.HASH, as test_hashlib
checks before it reads the SHA-3 objects' _capacity_bits, _rate_bits and
_suffix.
"""

import _hashlib

_GIL_MINSIZE = 2048

_NULL = _hashlib._NULL
_new_object = object.__new__


def _hash(fname, ossl_name, args, kwargs):
    """The _hashlib.HASH behind a new object: the constructors' arguments
    are (data=b'', *, usedforsecurity=True, string=None), parsed as
    Argument Clinic does.  usedforsecurity does not change a builtin
    digest, so OpenSSL is asked for one that serves either way."""
    if kwargs or len(args) > 1:
        data, usedforsecurity, string = _hashlib._parse(
            fname, args, kwargs, ('data',), ('usedforsecurity', 'string'))
        if usedforsecurity is not _NULL:
            bool(usedforsecurity)
        data = _hashlib._data_argument(data, string)
    else:
        data = args[0] if args else _NULL
    return _hashlib._hashlib_HASH(ossl_name, data, False)


def _make(cls, inner):
    self = _new_object(cls)
    self._setup(inner)
    return self


class BuiltinHash(metaclass=_hashlib._ImmutableType):
    """The methods and attributes every builtin hash object has."""

    __slots__ = ('_hash',)

    def _setup(self, inner):
        # A method of the class stores into its own slot far faster than
        # _make could from outside.
        self._hash = inner

    def copy(self):
        """Return a copy of the hash object."""
        return _make(type(self), self._hash.copy())

    def digest(self):
        """Return the digest value as a bytes object."""
        return self._hash.digest()

    def hexdigest(self):
        """Return the digest value as a string of hexadecimal digits."""
        return self._hash.hexdigest()

    def update(self, obj, /):
        """Update this hash object's state with the provided string."""
        self._hash.update(obj)

    @property
    def block_size(self):
        return self._hash.block_size

    @property
    def digest_size(self):
        return self._hash.digest_size

    @property
    def name(self):
        return self._hash.name

    def __reduce_ex__(self, protocol):
        raise TypeError("cannot pickle '%s.%s' object"
                        % (type(self).__module__, type(self).__qualname__))


def hash_type(module, name, base=BuiltinHash, namespace=None):
    """A new builtin hash type, called name in module: immutable, and
    neither instantiable unless namespace gives it a __new__, nor
    subclassable (Py_TPFLAGS_BASETYPE is not among the modules' flags)."""
    ns = {'__slots__': (), '__module__': module, '__qualname__': name}
    if namespace:
        ns.update(namespace)
    if '__new__' not in ns:
        def __new__(cls, *args, **kwargs):
            raise TypeError("cannot create '%s.%s' instances"
                            % (cls.__module__, cls.__qualname__))
        ns['__new__'] = __new__
    cls = _hashlib._ImmutableType(name, (base,), ns)
    _hashlib._immutable_types.add(cls)
    _hashlib._final_types.add(cls)
    return cls


def constructor(module, fname, cls, ossl_name, doc):
    """md5(), sha256(), ...: the module function that makes a cls."""
    def construct(*args, **kwargs):
        return _make(cls, _hash(fname, ossl_name, args, kwargs))
    construct.__name__ = construct.__qualname__ = fname
    construct.__module__ = module
    construct.__doc__ = doc
    return construct


def _sha3_new(cls, args, kwargs):
    return _make(cls, _hash('sha3_224', cls.__name__, args, kwargs))


class SHA3(BuiltinHash):
    """What _sha3's types share: they are instantiable, and know their
    sponge's capacity, rate and padding suffix."""

    __slots__ = ()

    def __new__(cls, *args, **kwargs):
        return _sha3_new(cls, args, kwargs)

    def update(self, obj, /):
        """Update this hash object's state with the provided bytes-like object."""
        self._hash.update(obj)

    @property
    def _capacity_bits(self):
        return 1600 - self._hash.block_size * 8

    @property
    def _rate_bits(self):
        return self._hash.block_size * 8

    @property
    def _suffix(self):
        return b'\x06'


def _shake_length(fname, args, kwargs):
    (length,) = _hashlib._parse(fname, args, kwargs, ('length',), required=1)
    length = _hashlib._unsigned_long(length)
    if length >= 1 << 29:
        raise ValueError('length is too large')
    return length


class SHAKE(SHA3):
    """_sha3's shake_128 and shake_256: digests of any length."""

    __slots__ = ()

    def digest(self, *args, **kwargs):
        """Return the digest value as a bytes object."""
        return self._hash.digest(_shake_length('digest', args, kwargs))

    def hexdigest(self, *args, **kwargs):
        """Return the digest value as a string of hexadecimal digits."""
        return self._hash.hexdigest(_shake_length('hexdigest', args, kwargs))

    @property
    def digest_size(self):
        return 0

    @property
    def _suffix(self):
        return b'\x1f'


_hashlib._immutable_types.update((BuiltinHash, SHA3, SHAKE))
