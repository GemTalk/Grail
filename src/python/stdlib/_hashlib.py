"""OpenSSL interface for hashlib module

Grail's ``_hashlib``: CPython's Modules/_hashopenssl.c (3.14.8), ported to
Python over the OpenSSL that GemStone ships, through ``_grail_openssl`` (as
``_ssl.py`` is).  CPython's hashlib.py and hmac.py are vendored unchanged and
take their digests, HMAC, pbkdf2_hmac and scrypt from here.  Each function
follows the C function of the same name -- same checks, same messages -- so a
behaviour question is answered by reading the C.

WHERE IT DIFFERS FROM _hashopenssl.c, ON PURPOSE:

  * A hash object holds no OpenSSL state while it is small.  Grail runs no
    finalizer when an object dies of reference counting -- it has none -- so
    an EVP_MD_CTX per object would leak one context per hashlib.sha256(...)
    call.  Instead a HASH keeps what it was given and digests it with one
    EVP_Q_digest call (HMAC: one HMAC call).  Only past _LIVE_AT bytes does it
    take a real context, whose free is registered with weakref.finalize, so a
    long stream is still hashed in constant memory.
  * No OpenSSL pointer is kept between calls (an EVP_MD is fetched where it
    is needed and freed again).  A deployed module's globals are committed,
    and a C pointer committed in one session is garbage in the next.
  * openssl_md_meth_names is found by fetching each digest the default
    provider can hold, not by EVP_MD_do_all_provided, whose callback CCallout
    cannot supply.  The answer is the same set.
"""

import _grail_openssl as _C
import gemstone as _gemstone
from _operator import _compare_digest

_P, _I, _UL, _CS, _S, _V = 'ptr', 'int32', 'uint64', 'const char*', 'char*', 'void'

_GIL_MINSIZE = 2048
# A stream bigger than this gets an OpenSSL context of its own (see above).
_LIVE_AT = 1 << 20
_INT_MAX = 2**31 - 1
_LONG_MAX = 2**63 - 1
_EVP_MD_FLAG_XOF = 0x2

_NULL = object()   # an argument that was not given


# Called directly, not through a wrapper: forwarding *args costs more than
# the OpenSSL call.  Likewise object.__new__ is looked up once (#2809).
_call = _C.call
_new_object = object.__new__


# ------------------------------------------------------------ immutable types

_immutable_types = set()


class _ImmutableType(type):
    """Py_TPFLAGS_IMMUTABLETYPE, which _hashopenssl.c's types carry, and
    HMAC's missing Py_TPFLAGS_BASETYPE.  Only the types named at the end of
    the module refuse: Grail's class creation stores into a class it is still
    building (#2807).  type_setattro words a delete as a set."""

    def __new__(mcls, name, bases, namespace, **kwargs):
        for base in bases:
            if base in _final_types:
                raise TypeError("type '%s.%s' is not an acceptable base type"
                                % (base.__module__, base.__qualname__))
        return super().__new__(mcls, name, bases, namespace, **kwargs)

    def __setattr__(cls, name, value):
        if cls in _immutable_types:
            raise TypeError(f"cannot set {name!r} attribute of immutable "
                            f"type '{cls.__module__}.{cls.__qualname__}'")
        type.__setattr__(cls, name, value)

    def __delattr__(cls, name):
        if cls in _immutable_types:
            raise TypeError(f"cannot set {name!r} attribute of immutable "
                            f"type '{cls.__module__}.{cls.__qualname__}'")
        type.__delattr__(cls, name)


_final_types = set()


class UnsupportedDigestmodError(ValueError):
    pass


# ------------------------------------------------------------ errors

def _ssl_error(exc, fallback):
    """raise_ssl_error(): the last OpenSSL error as exc, else fallback."""
    code = _call('ERR_peek_last_error', _UL, ())
    if code:
        _call('ERR_clear_error', _V, ())
        lib = _call('ERR_lib_error_string', _S, (_UL,), code)
        reason = _call('ERR_reason_error_string', _S, (_UL,), code)
        reason = reason.decode('ascii', 'replace') if reason else ''
        if lib:
            return exc('[%s] %s' % (lib.decode('ascii', 'replace'), reason))
        return exc(reason)
    return exc(fallback)


def _notify_ssl_error():
    return _ssl_error(ValueError, 'no reason supplied')


# ------------------------------------------------------------ the digests

# py_hashes: Python's name, its alias, OpenSSL's name, OpenSSL's NID, and the
# digest and block sizes, which are each algorithm's own constants.
_HASHES = (
    ('md5', 'MD5', 'MD5', 4, 16, 64),
    ('sha1', 'SHA1', 'SHA1', 64, 20, 64),
    ('sha224', 'SHA224', 'SHA224', 675, 28, 64),
    ('sha256', 'SHA256', 'SHA256', 672, 32, 64),
    ('sha384', 'SHA384', 'SHA384', 673, 48, 128),
    ('sha512', 'SHA512', 'SHA512', 674, 64, 128),
    ('sha512_224', 'SHA512_224', 'SHA512-224', 1094, 28, 128),
    ('sha512_256', 'SHA512_256', 'SHA512-256', 1095, 32, 128),
    ('sha3_224', None, 'SHA3-224', 1096, 28, 144),
    ('sha3_256', None, 'SHA3-256', 1097, 32, 136),
    ('sha3_384', None, 'SHA3-384', 1098, 48, 104),
    ('sha3_512', None, 'SHA3-512', 1099, 64, 72),
    ('shake_128', None, 'SHAKE128', 1100, 0, 168),
    ('shake_256', None, 'SHAKE256', 1101, 0, 136),
    ('blake2s', 'blake2s256', 'BLAKE2S-256', 1057, 32, 64),
    ('blake2b', 'blake2b512', 'BLAKE2B-512', 1056, 64, 128),
)

# An algorithm, as a hash object needs it:
#   (python name, OpenSSL name, digest size, block size, is an XOF)
_INFO = {}
_NID_NAME = {}
for _py, _alias, _ossl, _nid, _size, _block in _HASHES:
    _INFO[_py] = (_py, _ossl, _size, _block, _nid in (1100, 1101))
    if _alias is not None:
        _INFO[_alias] = _INFO[_py]
    _NID_NAME[_nid] = _py
del _py, _alias, _ossl, _nid, _size, _block


def _fetch(ossl, usedforsecurity):
    """EVP_MD_fetch, None when the provider has no such digest."""
    return _call('EVP_MD_fetch', _P, (_P, _CS, _CS), None, ossl,
                 None if usedforsecurity else '-fips')


def _free_md(md):
    _call('EVP_MD_free', _V, (_P,), md)


def _py_digest_name(md):
    """py_digest_name(): Python's name for md, else OpenSSL's long name."""
    nid = _call('EVP_MD_get_type', _I, (_P,), md)
    name = _NID_NAME.get(nid)
    if name is not None:
        return name
    name = _call('OBJ_nid2ln', _S, (_I,), nid) or \
        _call('OBJ_nid2sn', _S, (_I,), nid)
    return name.decode('ascii')


def _info_for(name, usedforsecurity=True):
    """py_digest_by_name(): the algorithm, or UnsupportedDigestmodError.

    CPython fetches each EVP_MD once and keeps it in the module state.  A
    pointer cannot be kept here, but the answer can: that the provider has
    the digest is remembered for the session, in SessionTemps, so a known
    algorithm costs a fetch only the first time."""
    info = _INFO.get(name)
    if info is not None:
        known = _gemstone.sessionDict('_hashlib.available')
        key = info[1] if usedforsecurity else info[1] + ' -fips'
        if key in known:
            return info
        md = _fetch(info[1], usedforsecurity)
        if md is None:
            raise _ssl_error(UnsupportedDigestmodError,
                             'unsupported hash type %s' % name)
        _free_md(md)
        known[key] = True
        return info
    md = _fetch(name, usedforsecurity)
    if md is None:
        raise _ssl_error(UnsupportedDigestmodError,
                         'unsupported hash type %s' % name)
    try:
        flags = _call('EVP_MD_get_flags', _UL, (_P,), md)
        return (_py_digest_name(md), name,
                _call('EVP_MD_get_size', _I, (_P,), md),
                _call('EVP_MD_get_block_size', _I, (_P,), md),
                bool(flags & _EVP_MD_FLAG_XOF))
    finally:
        _free_md(md)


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
    """_PyNumber_Index(), with its message."""
    if isinstance(obj, int):
        return int(obj)
    index = getattr(type(obj), '__index__', None)
    if index is None or isinstance(obj, float):
        raise TypeError("'%s' object cannot be interpreted as an integer"
                        % type(obj).__name__)
    return index(obj)


def _long_arg(obj, ctype='long'):
    """clinic's long and Py_ssize_t converters."""
    value = _as_index(obj)
    if not -2**63 <= value <= _LONG_MAX:
        raise OverflowError('Python int too large to convert to C %s' % ctype)
    return value


def _unsigned_long(obj):
    """clinic's unsigned_long converter."""
    value = _as_index(obj)
    if value < 0:
        raise ValueError('Cannot convert negative int')
    if value >> 64:
        raise OverflowError('Python int too large for C unsigned long')
    return value


def _str_arg(fname, argname, obj):
    """_PyArg_BadArgument's message, which names None as None."""
    if not isinstance(obj, str):
        raise TypeError('%s() argument %r must be str, not %s'
                        % (fname, argname, 'None' if obj is None
                           else type(obj).__name__))
    return obj


# ------------------------------------------------------------ arguments

def _parse(fname, args, kwargs, pos, kwonly=(), required=0):
    """Argument Clinic's parsing, with its messages and its order: a value
    given by name and by position first, then an unknown keyword."""
    npos = len(pos)
    nargs = len(args)
    given = nargs + (len(kwargs) if kwargs else 0)
    total = npos + len(kwonly)
    if given > total:
        raise TypeError('%s() takes at most %d %sargument%s (%d given)'
                        % (fname, total, '' if nargs else 'keyword ',
                           '' if total == 1 else 's', given))
    if nargs > npos:
        if npos == 0:
            raise TypeError('%s() takes no positional arguments' % fname)
        raise TypeError('%s() takes %s %d positional argument%s (%d given)'
                        % (fname, 'exactly' if required >= npos else 'at most',
                           npos, '' if npos == 1 else 's', nargs))
    names = pos + kwonly
    values = list(args) + [_NULL] * (len(names) - len(args))
    if kwargs:
        for key, value in kwargs.items():
            if key in names:
                i = names.index(key)
                if i < len(args):
                    raise TypeError(
                        "argument for %s() given by name ('%s') and "
                        "position (%d)" % (fname, key, i + 1))
                values[i] = value
        for key in kwargs:
            if key not in names:
                raise TypeError('%s() got an unexpected keyword argument %r'
                                % (fname, key))
    for i in range(required):
        if values[i] is _NULL:
            raise TypeError("%s() missing required argument '%s' (pos %d)"
                            % (fname, names[i], i + 1))
    return values


def _data_argument(data, string):
    """_Py_hashlib_data_argument(): the data to hash, or _NULL for none.
    An explicit None is data, and hashing it is a TypeError, as in CPython."""
    if string is _NULL:
        return data
    if data is _NULL:
        return string
    raise TypeError("'data' and 'string' are mutually exclusive and support "
                    "for 'string' keyword parameter is slated for removal in "
                    "a future version.")


# ------------------------------------------------------------ HASH

class _Live:
    """An OpenSSL digest context, freed when its HASH dies."""

    def __init__(self, ctx):
        self.ctx = ctx
        import weakref
        weakref.finalize(self, _call, 'EVP_MD_CTX_free', _V, (_P,), ctx)


def _new_ctx(info, usedforsecurity=True):
    md = _fetch(info[1], usedforsecurity)
    if md is None:
        raise _notify_ssl_error()
    try:
        ctx = _call('EVP_MD_CTX_new', _P, ())
        if ctx is None:
            raise MemoryError()
        if not _call('EVP_DigestInit_ex', _I, (_P, _P, _P), ctx, md, None):
            _call('EVP_MD_CTX_free', _V, (_P,), ctx)
            raise _notify_ssl_error()
        return ctx
    finally:
        _free_md(md)


def _update_ctx(ctx, data):
    if data and not _call('EVP_DigestUpdate', _I, (_P, _P, _UL),
                          ctx, data, len(data)):
        raise _notify_ssl_error()


class HASH(metaclass=_ImmutableType):
    """A hash is an object used to calculate a checksum of a string of information.

Methods:

update() -- updates the current digest with an additional string
digest() -- return the current digest value
hexdigest() -- return the current digest as a string of hexadecimal digits
copy() -- return a copy of the current hash object

Attributes:

name -- the hash algorithm being used by this object
digest_size -- number of bytes in this hashes output"""

    __slots__ = ('_info', '_security', '_parts', '_pending', '_live')

    def __new__(cls, *args, **kwargs):
        raise TypeError("cannot create '%s.%s' instances"
                        % (cls.__module__, cls.__qualname__))

    def _setup(self, info, usedforsecurity, parts, pending, live):
        # The stores are made here, by a method of the class, because Grail
        # stores into a receiver's slots far faster than into another
        # object's (an outside store goes through the generic setattr).
        self._info = info
        self._security = usedforsecurity
        self._parts = parts
        self._pending = pending
        self._live = live

    def _go_live(self):
        ctx = _new_ctx(self._info, self._security)
        try:
            for part in self._parts:
                _update_ctx(ctx, part)
        except BaseException:
            _call('EVP_MD_CTX_free', _V, (_P,), ctx)
            raise
        self._live = _Live(ctx)
        self._parts = None
        self._pending = 0

    def update(self, obj, /):
        """Update this hash object's state with the provided string."""
        data = _hash_data(obj)
        if self._live is not None:
            _update_ctx(self._live.ctx, data)
            return None
        if data:
            self._parts.append(data)
            self._pending += len(data)
            if self._pending > _LIVE_AT:
                self._go_live()
        return None

    def _final(self, length=None):
        """The digest of what was given so far; length for an XOF."""
        info = self._info
        if self._live is not None:
            temp = _call('EVP_MD_CTX_new', _P, ())
            try:
                if not _call('EVP_MD_CTX_copy_ex', _I, (_P, _P),
                             temp, self._live.ctx):
                    raise _notify_ssl_error()
                return _finish(temp, info, length)
            finally:
                _call('EVP_MD_CTX_free', _V, (_P,), temp)
        parts = self._parts
        if len(parts) > 1:
            data = b''.join(parts)
            self._parts = [data]
        else:
            data = parts[0] if parts else b''
        if length is None:
            # One call for the whole digest.  Not an XOF, so its size is
            # known and EVP_Q_digest's size argument can be NULL.
            out = _C.malloc(64)
            if not _call('EVP_Q_digest', _I, (_P, _CS, _CS, _P, _UL, _P, _P),
                         None, info[1], None if self._security else '-fips',
                         data, len(data), out, None):
                raise _notify_ssl_error()
            return _C.read(out, 0, info[2])
        ctx = _new_ctx(info, self._security)
        try:
            _update_ctx(ctx, data)
            return _finish(ctx, info, length)
        finally:
            _call('EVP_MD_CTX_free', _V, (_P,), ctx)

    def digest(self):
        """Return the digest value as a bytes object."""
        return self._final()

    def hexdigest(self):
        """Return the digest value as a string of hexadecimal digits."""
        return self._final().hex()

    def copy(self):
        """Return a copy of the hash object."""
        other = _new_object(type(self))
        if self._live is None:
            other._setup(self._info, self._security, list(self._parts),
                         self._pending, None)
            return other
        ctx = _call('EVP_MD_CTX_new', _P, ())
        if not _call('EVP_MD_CTX_copy_ex', _I, (_P, _P), ctx, self._live.ctx):
            _call('EVP_MD_CTX_free', _V, (_P,), ctx)
            raise _notify_ssl_error()
        other._setup(self._info, self._security, None, 0, _Live(ctx))
        return other

    @property
    def digest_size(self):
        return self._info[2]

    @property
    def block_size(self):
        return self._info[3]

    @property
    def name(self):
        """algorithm name."""
        return self._info[0]

    def __repr__(self):
        t = type(self)
        return '<%s %s.%s object @ %#x>' % (self._info[0], t.__module__,
                                           t.__qualname__, id(self))

    def __reduce__(self):
        raise TypeError("cannot pickle '%s.%s' object"
                        % (type(self).__module__, type(self).__qualname__))


def _finish(ctx, info, length):
    if length is None:
        out = _C.malloc(64)
        if not _call('EVP_DigestFinal_ex', _I, (_P, _P, _P), ctx, out, None):
            raise _notify_ssl_error()
        return _C.read(out, 0, info[2])
    if length == 0:
        return b''
    out = _C.malloc(length)
    if not _call('EVP_DigestFinalXOF', _I, (_P, _P, _UL), ctx, out, length):
        raise _notify_ssl_error()
    return _C.read(out, 0, length)


def _xof_length(fname, args, kwargs):
    (length,) = _parse(fname, args, kwargs, ('length',), required=1)
    return _long_arg(length, 'ssize_t')


class HASHXOF(HASH):
    """A hash is an object used to calculate a checksum of a string of information.

Methods:

update() -- updates the current digest with an additional string
digest(length) -- return the current digest value
hexdigest(length) -- return the current digest as a string of hexadecimal digits
copy() -- return a copy of the current hash object

Attributes:

name -- the hash algorithm being used by this object
digest_size -- number of bytes in this hashes output"""

    __slots__ = ()

    def digest(self, *args, **kwargs):
        """Return the digest value as a bytes object."""
        length = _xof_length('digest', args, kwargs)
        if length < 0:
            raise SystemError('Negative size passed to '
                              'PyBytes_FromStringAndSize')
        return self._final(length)

    def hexdigest(self, *args, **kwargs):
        """Return the digest value as a string of hexadecimal digits."""
        length = _xof_length('hexdigest', args, kwargs)
        if length < 0:
            raise MemoryError()
        return self._final(length).hex()

    @property
    def digest_size(self):
        return 0


def _hashlib_HASH(name, data, usedforsecurity):
    """_hashlib_HASH(): a new hash object for the named algorithm; data is
    _NULL when none was given."""
    data = None if data is _NULL else _hash_data(data)
    info = _info_for(name, usedforsecurity)
    self = _new_object(HASHXOF if info[4] else HASH)
    if data:
        self._setup(info, usedforsecurity, [data], len(data), None)
        if len(data) > _LIVE_AT:
            self._go_live()
    else:
        self._setup(info, usedforsecurity, [], 0, None)
    return self


def _construct(fname, name, args, kwargs):
    """CALL_HASHLIB_NEW for the openssl_<name> constructors."""
    if not kwargs and len(args) <= 1:
        return _hashlib_HASH(name, args[0] if args else _NULL, True)
    data, usedforsecurity, string = _parse(
        fname, args, kwargs, ('data',), ('usedforsecurity', 'string'))
    data = _data_argument(data, string)
    return _hashlib_HASH(name, data, True if usedforsecurity is _NULL
                         else bool(usedforsecurity))


def new(*args, **kwargs):
    """Return a new hash object using the named algorithm.

An optional string argument may be provided and will be
automatically hashed.

The MD5 and SHA1 algorithms are always supported."""
    if not kwargs and 0 < len(args) <= 2:
        # hashlib.py's call: new(name) or new(name, data).
        name = _str_arg('new', 'name', args[0])
        return _hashlib_HASH(name, args[1] if len(args) == 2 else _NULL, True)
    name, data, usedforsecurity, string = _parse(
        'new', args, kwargs, ('name', 'data'), ('usedforsecurity', 'string'),
        required=1)
    name = _str_arg('new', 'name', name)
    data = _data_argument(data, string)
    return _hashlib_HASH(name, data, True if usedforsecurity is _NULL
                         else bool(usedforsecurity))


def openssl_md5(*args, **kwargs):
    """Returns a md5 hash object; optionally initialized with a string"""
    return _construct('openssl_md5', 'md5', args, kwargs)


def openssl_sha1(*args, **kwargs):
    """Returns a sha1 hash object; optionally initialized with a string"""
    return _construct('openssl_sha1', 'sha1', args, kwargs)


def openssl_sha224(*args, **kwargs):
    """Returns a sha224 hash object; optionally initialized with a string"""
    return _construct('openssl_sha224', 'sha224', args, kwargs)


def openssl_sha256(*args, **kwargs):
    """Returns a sha256 hash object; optionally initialized with a string"""
    return _construct('openssl_sha256', 'sha256', args, kwargs)


def openssl_sha384(*args, **kwargs):
    """Returns a sha384 hash object; optionally initialized with a string"""
    return _construct('openssl_sha384', 'sha384', args, kwargs)


def openssl_sha512(*args, **kwargs):
    """Returns a sha512 hash object; optionally initialized with a string"""
    return _construct('openssl_sha512', 'sha512', args, kwargs)


def openssl_sha3_224(*args, **kwargs):
    """Returns a sha3-224 hash object; optionally initialized with a string"""
    return _construct('openssl_sha3_224', 'sha3_224', args, kwargs)


def openssl_sha3_256(*args, **kwargs):
    """Returns a sha3-256 hash object; optionally initialized with a string"""
    return _construct('openssl_sha3_256', 'sha3_256', args, kwargs)


def openssl_sha3_384(*args, **kwargs):
    """Returns a sha3-384 hash object; optionally initialized with a string"""
    return _construct('openssl_sha3_384', 'sha3_384', args, kwargs)


def openssl_sha3_512(*args, **kwargs):
    """Returns a sha3-512 hash object; optionally initialized with a string"""
    return _construct('openssl_sha3_512', 'sha3_512', args, kwargs)


def openssl_shake_128(*args, **kwargs):
    """Returns a shake-128 variable hash object; optionally initialized with a string"""
    return _construct('openssl_shake_128', 'shake_128', args, kwargs)


def openssl_shake_256(*args, **kwargs):
    """Returns a shake-256 variable hash object; optionally initialized with a string"""
    return _construct('openssl_shake_256', 'shake_256', args, kwargs)


_CONSTRUCTORS = {
    openssl_md5: 'md5', openssl_sha1: 'sha1', openssl_sha224: 'sha224',
    openssl_sha256: 'sha256', openssl_sha384: 'sha384',
    openssl_sha512: 'sha512', openssl_sha3_224: 'sha3_224',
    openssl_sha3_256: 'sha3_256', openssl_sha3_384: 'sha3_384',
    openssl_sha3_512: 'sha3_512', openssl_shake_128: 'shake_128',
    openssl_shake_256: 'shake_256',
}


def _digestmod_name(digestmod):
    """py_digest_by_digestmod(): a digest name, or a constructor's."""
    if isinstance(digestmod, str):
        return digestmod
    try:
        name = _CONSTRUCTORS.get(digestmod)
    except TypeError:
        name = None
    if name is None:
        # A deployed module that imports one of the constructors holds a
        # copy of the function, not the function (#2750); it is still ours.
        fname = getattr(digestmod, '__name__', None)
        if (getattr(digestmod, '__module__', None) == '_hashlib'
                and isinstance(fname, str) and fname.startswith('openssl_')
                and getattr(_CONSTRUCTORS_BY_NAME.get(fname), '__name__',
                            None) == fname):
            name = fname[len('openssl_'):]
    if name is None:
        raise UnsupportedDigestmodError('Unsupported digestmod %r'
                                        % (digestmod,))
    return name


_CONSTRUCTORS_BY_NAME = {f.__name__: f for f in _CONSTRUCTORS}


# ------------------------------------------------------------ KDFs

def pbkdf2_hmac(*args, **kwargs):
    """Password based key derivation function 2 (PKCS #5 v2.0) with HMAC as pseudorandom function."""
    hash_name, password, salt, iterations, dklen = _parse(
        'pbkdf2_hmac', args, kwargs,
        ('hash_name', 'password', 'salt', 'iterations', 'dklen'), required=4)
    hash_name = _str_arg('pbkdf2_hmac', 'hash_name', hash_name)
    password = _buffer_arg(password)
    salt = _buffer_arg(salt)
    iterations = _long_arg(iterations)
    info = _info_for(hash_name)
    if len(password) > _INT_MAX:
        raise OverflowError('password is too long.')
    if len(salt) > _INT_MAX:
        raise OverflowError('salt is too long.')
    if iterations < 1:
        raise ValueError('iteration value must be greater than 0.')
    if iterations > _INT_MAX:
        raise OverflowError('iteration value is too great.')
    if dklen is _NULL or dklen is None:
        dklen = info[2]
    else:
        dklen = _long_arg(dklen)
    if dklen < 1:
        raise ValueError('key length must be greater than 0.')
    if dklen > _INT_MAX:
        raise OverflowError('key length is too great.')
    md = _fetch(info[1], True)
    if md is None:
        raise _notify_ssl_error()
    try:
        out = _C.malloc(dklen)
        if not _call('PKCS5_PBKDF2_HMAC', _I,
                     (_P, _I, _P, _I, _I, _P, _I, _P),
                     password, len(password), salt, len(salt),
                     iterations, md, dklen, out):
            raise _notify_ssl_error()
        return _C.read(out, 0, dklen)
    finally:
        _free_md(md)


def scrypt(*args, **kwargs):
    """scrypt password-based key derivation function."""
    password, salt, n, r, p, maxmem, dklen = _parse(
        'scrypt', args, kwargs, ('password',),
        ('salt', 'n', 'r', 'p', 'maxmem', 'dklen'), required=1)
    for i, argname in ((1, 'salt'), (2, 'n'), (3, 'r'), (4, 'p')):
        if (salt, n, r, p)[i - 1] is _NULL:
            raise TypeError("scrypt() missing required argument '%s' (pos %d)"
                            % (argname, i + 1))
    password = _buffer_arg(password)
    salt = _buffer_arg(salt)
    n = _unsigned_long(n)
    r = _unsigned_long(r)
    p = _unsigned_long(p)
    maxmem = 0 if maxmem is _NULL else _long_arg(maxmem)
    dklen = 64 if dklen is _NULL else _long_arg(dklen)
    if len(password) > _INT_MAX:
        raise OverflowError('password is too long.')
    if len(salt) > _INT_MAX:
        raise OverflowError('salt is too long.')
    if n < 2 or n & (n - 1):
        raise ValueError('n must be a power of 2.')
    if maxmem < 0 or maxmem > _INT_MAX:
        raise ValueError('maxmem must be positive and smaller than %d'
                         % _INT_MAX)
    if dklen < 1 or dklen > _INT_MAX:
        raise ValueError('dklen must be greater than 0 and smaller than %d'
                         % _INT_MAX)
    types = (_P, _UL, _P, _UL, _UL, _UL, _UL, _UL, _P, _UL)
    if not _call('EVP_PBE_scrypt', _I, types, None, 0, None, 0,
                 n, r, p, maxmem, None, 0):
        raise _ssl_error(ValueError, 'Invalid parameter combination for '
                         'n, r, p, maxmem.')
    out = _C.malloc(dklen)
    if not _call('EVP_PBE_scrypt', _I, types, password, len(password),
                 salt, len(salt), n, r, p, maxmem, out, dklen):
        raise _notify_ssl_error()
    return _C.read(out, 0, dklen)


# ------------------------------------------------------------ HMAC

def _hmac(info, key, data):
    """One HMAC() call: the HMAC of data under key.  The digest comes from
    EVP_get_digestbyname, which needs no free (HMAC() fetches it from the
    default provider, as an EVP_MD_fetch with no properties would), and
    the result's size is the digest's, so HMAC() is not asked for it."""
    md = _call('EVP_get_digestbyname', _P, (_CS,), info[1])
    if md is None:
        raise _notify_ssl_error()
    out = _C.malloc(64)
    if _call('HMAC', _P, (_P, _P, _I, _P, _UL, _P, _P), md, key, len(key),
             data, len(data), out, None) is None:
        raise _notify_ssl_error()
    return _C.read(out, 0, info[2])


def hmac_digest(*args, **kwargs):
    """Single-shot HMAC."""
    if len(args) == 3 and not kwargs:
        # hmac.py's call.  _parse is the general case, and costs more than
        # the HMAC.
        key, msg, digest = args
    else:
        key, msg, digest = _parse('hmac_digest', args, kwargs,
                                  ('key', 'msg', 'digest'), required=3)
    key = _buffer_arg(key)
    msg = _buffer_arg(msg)
    if len(key) > _INT_MAX:
        raise OverflowError('key is too long.')
    if len(msg) > _INT_MAX:
        raise OverflowError('msg is too long.')
    info = _info_for(_digestmod_name(digest))
    return _hmac(info, key, msg)


class _LiveHMAC:
    """An OpenSSL HMAC context, freed when its HMAC dies."""

    def __init__(self, ctx):
        self.ctx = ctx
        import weakref
        weakref.finalize(self, _call, 'HMAC_CTX_free', _V, (_P,), ctx)


class HMAC(metaclass=_ImmutableType):
    """The object used to calculate HMAC of a message.

Methods:

update() -- updates the current digest with an additional string
digest() -- return the current digest value
hexdigest() -- return the current digest as a string of hexadecimal digits
copy() -- return a copy of the current hash object

Attributes:

name -- the name, including the hash algorithm used by this object
digest_size -- number of bytes in digest() output
"""

    __slots__ = ('_info', '_key', '_parts', '_pending', '_live')

    def __new__(cls, *args, **kwargs):
        raise TypeError("cannot create '%s.%s' instances"
                        % (cls.__module__, cls.__qualname__))

    def _setup(self, info, key, parts, pending, live):
        # Stored by a method of the class, as HASH._setup says why.
        self._info = info
        self._key = key
        self._parts = parts
        self._pending = pending
        self._live = live

    def _go_live(self):
        md = _fetch(self._info[1], True)
        if md is None:
            raise _notify_ssl_error()
        ctx = _call('HMAC_CTX_new', _P, ())
        try:
            if not _call('HMAC_Init_ex', _I, (_P, _P, _I, _P, _P),
                         ctx, self._key, len(self._key), md, None):
                raise _notify_ssl_error()
            for part in self._parts:
                if not _call('HMAC_Update', _I, (_P, _P, _UL),
                             ctx, part, len(part)):
                    raise _notify_ssl_error()
        except BaseException:
            _call('HMAC_CTX_free', _V, (_P,), ctx)
            raise
        finally:
            _free_md(md)
        self._live = _LiveHMAC(ctx)
        self._parts = None
        self._pending = 0

    def update(self, *args, **kwargs):
        """Update the HMAC object with msg."""
        if len(args) == 1 and not kwargs:
            msg = args[0]
        else:
            (msg,) = _parse('update', args, kwargs, ('msg',), required=1)
        data = _hash_data(msg)
        if self._live is not None:
            if data and not _call('HMAC_Update', _I, (_P, _P, _UL),
                                  self._live.ctx, data, len(data)):
                raise _notify_ssl_error()
            return None
        if data:
            self._parts.append(data)
            self._pending += len(data)
            if self._pending > _LIVE_AT:
                self._go_live()
        return None

    def digest(self):
        """Return the digest of the bytes passed to the update() method so far."""
        if self._live is None:
            parts = self._parts
            if len(parts) > 1:
                parts[:] = [b''.join(parts)]
            return _hmac(self._info, self._key, parts[0] if parts else b'')
        temp = _call('HMAC_CTX_new', _P, ())
        try:
            if not _call('HMAC_CTX_copy', _I, (_P, _P), temp, self._live.ctx):
                raise _notify_ssl_error()
            out = _C.malloc(64)
            size = _C.malloc(4)
            if not _call('HMAC_Final', _I, (_P, _P, _P), temp, out, size):
                raise _notify_ssl_error()
            return _C.read(out, 0, _C.read_int(size, 0, 4, False))
        finally:
            _call('HMAC_CTX_free', _V, (_P,), temp)

    def hexdigest(self):
        """Return hexadecimal digest of the bytes passed to the update() method so far.

This may be used to exchange the value safely in email or other
non-binary environments."""
        return self.digest().hex()

    def copy(self):
        """Return a copy ("clone") of the HMAC object."""
        other = _new_object(type(self))
        if self._live is None:
            other._setup(self._info, self._key, list(self._parts),
                         self._pending, None)
            return other
        ctx = _call('HMAC_CTX_new', _P, ())
        if not _call('HMAC_CTX_copy', _I, (_P, _P), ctx, self._live.ctx):
            _call('HMAC_CTX_free', _V, (_P,), ctx)
            raise _notify_ssl_error()
        other._setup(self._info, self._key, None, 0, _LiveHMAC(ctx))
        return other

    @property
    def digest_size(self):
        return self._info[2]

    @property
    def block_size(self):
        return self._info[3]

    @property
    def name(self):
        return 'hmac-' + self._info[0]

    def __repr__(self):
        return '<%s HMAC object @ %#x>' % (self._info[0], id(self))

    def __reduce__(self):
        raise TypeError("cannot pickle '_hashlib.HMAC' object")


def hmac_new(*args, **kwargs):
    """Return a new hmac object."""
    if len(args) == 2 and len(kwargs) == 1 and 'digestmod' in kwargs:
        # hmac.py's call: hmac_new(key, msg, digestmod=digestmod).
        key, msg = args
        digestmod = kwargs['digestmod']
    else:
        key, msg, digestmod = _parse('hmac_new', args, kwargs,
                                     ('key', 'msg', 'digestmod'), required=1)
    key = _buffer_arg(key)
    if len(key) > _INT_MAX:
        raise OverflowError('key is too long.')
    if digestmod is _NULL:
        raise TypeError("Missing required parameter 'digestmod'.")
    info = _info_for(_digestmod_name(digestmod))
    if info[4] or info[2] == 0:
        # HMAC_Init_ex refuses an XOF; ask it, for OpenSSL's own message.
        _hmac(info, key, b'')
    self = _new_object(HMAC)
    self._setup(info, key, [], 0, None)
    if msg is not _NULL and msg is not None:
        self.update(msg)
    return self


# ------------------------------------------------------------ the rest

def get_fips_mode():
    """Determine the OpenSSL FIPS mode of operation.

For OpenSSL 3.0.0 and newer it returns the state of the default provider
in the default OSSL context. It's not quite the same as FIPS_mode() but
good enough for unittests.

Effectively any non-zero return value indicates FIPS mode;
values other than 1 may have additional significance."""
    return _call('EVP_default_properties_is_fips_enabled', _I, (_P,), None)


def compare_digest(*args, **kwargs):
    """Return 'a == b'.

This function uses an approach designed to prevent
timing analysis, making it appropriate for cryptography.

a and b must both be of the same type: either str (ASCII only),
or any bytes-like object.

Note: If a and b are of different lengths, or if an error occurs,
a timing attack could theoretically reveal information about the
types and lengths of a and b--but not their values."""
    if kwargs:
        raise TypeError('_hashlib.compare_digest() takes no keyword arguments')
    if len(args) != 2:
        raise TypeError('compare_digest expected 2 arguments, got %d'
                        % len(args))
    return _compare_digest(*args)


def _md_meth_names():
    """hashlib_md_meth_names(): every digest the default provider has, by
    Python's name.  Those without a NID are not counted, as in CPython."""
    names = set()
    for ossl in ('MD5', 'SHA1', 'SHA224', 'SHA256', 'SHA384', 'SHA512',
                 'SHA512-224', 'SHA512-256', 'SHA3-224', 'SHA3-256',
                 'SHA3-384', 'SHA3-512', 'SHAKE128', 'SHAKE256',
                 'BLAKE2B-512', 'BLAKE2S-256', 'SM3', 'RIPEMD-160',
                 'MD5-SHA1', 'MD4', 'MDC2', 'WHIRLPOOL'):
        md = _fetch(ossl, True)
        if md is None:
            continue
        try:
            if _call('EVP_MD_get_type', _I, (_P,), md):
                names.add(_py_digest_name(md))
        finally:
            _free_md(md)
    _call('ERR_clear_error', _V, ())
    return frozenset(names)


openssl_md_meth_names = _md_meth_names()

import types as _types
_constructors = _types.MappingProxyType(_CONSTRUCTORS)
del _types

_immutable_types.update((HASH, HASHXOF, HMAC))
_final_types.add(HMAC)
