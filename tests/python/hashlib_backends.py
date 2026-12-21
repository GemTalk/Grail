"""hashlib's backends behave as CPython's: _hashlib, _blake2, and the builtin
_md5, _sha1, _sha2 and _sha3 (#1432).

Grail's hashlib is CPython's hashlib.py over Python ports of the C modules
under it: _hashlib over GemStone's OpenSSL, _blake2 written out from RFC 7693,
and the four builtin modules over _hashlib.  This checks what each answers --
digests, names, sizes, copies, the streaming path past _hashlib's 1 MiB
threshold, and the C modules' argument errors and messages -- against
CPython's answers.

Left out: what depends on the OpenSSL build (OpenSSL's own error text, the
full openssl_md_meth_names), and what open defects change: a keyword spelled
``_'' (#2806), a metaclass __delattr__ (#2808), ``(1234).new'' (#2748).

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import hashlib
import hmac
import io
import pickle
import sys

import _blake2
import _hashlib
import _md5
import _sha1
import _sha2
import _sha3

r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


H = _hashlib
B = _blake2


def _err(thunk):
    try:
        thunk()
    except Exception as e:
        return e


def _stream(make, size, chunk):
    h = make()
    piece = bytes(range(256)) * (chunk // 256)
    for _ in range(size // chunk):
        h.update(piece)
    return h

# ---------------------------------------------------------------- _hashlib

t('md5', lambda: H.openssl_md5(b'abc').hexdigest())
t('sha1', lambda: H.openssl_sha1(b'abc').hexdigest())
t('sha224', lambda: H.openssl_sha224(b'abc').hexdigest())
t('sha256', lambda: H.openssl_sha256(b'abc').hexdigest())
t('sha384', lambda: H.openssl_sha384(b'abc').hexdigest())
t('sha512', lambda: H.openssl_sha512(b'abc').hexdigest())
t('sha3_224', lambda: H.openssl_sha3_224(b'abc').hexdigest())
t('sha3_512', lambda: H.openssl_sha3_512(b'abc').hexdigest())
t('shake_128', lambda: H.openssl_shake_128(b'abc').hexdigest(20))
t('shake_256 0', lambda: H.openssl_shake_256(b'abc').digest(0))
t('new SHA256', lambda: H.new('SHA256', b'abc').hexdigest())
t('new names', lambda: (H.new('SHA256').name, H.new('sha3-256').name,
                        H.new('blake2b512').name, H.new('sha512_224').name))
t('sizes', lambda: [(h.digest_size, h.block_size) for h in
                    (H.openssl_md5(), H.openssl_sha3_224(),
                     H.openssl_shake_128(), H.new('sha512_256'))])
t('copy', lambda: (lambda h: (h.copy().hexdigest(), h.update(b'b'),
                              h.hexdigest()))(H.openssl_sha1(b'a')))
t('update types', lambda: H.openssl_md5(bytearray(b'ab')).hexdigest()
  == H.openssl_md5(memoryview(b'xaby')[1:3]).hexdigest())
t('string kw', lambda: H.openssl_md5(string=b'abc').hexdigest())
t('data kw', lambda: H.new(name='md5', data=b'abc').hexdigest())
t('usedforsecurity', lambda: H.new('md5', b'abc',
                                   usedforsecurity=False).hexdigest())
t('str data', lambda: H.openssl_md5('x'))
t('int data', lambda: H.openssl_md5(1))
t('None data', lambda: H.openssl_md5(None))
t('new None data', lambda: H.new('md5', None))
t('new int name', lambda: H.new(1))
t('new None name', lambda: H.new(None))
t('dup', lambda: H.openssl_md5(b'', data=b''))
t('new dup', lambda: H.new('md5', b'', data=b''))
t('conflict', lambda: H.openssl_md5(data=b'', string=b''))
t('md5 2 positional', lambda: H.openssl_md5(b'', b''))
t('md5 4 positional', lambda: H.openssl_md5(b'', b'', b'', b''))
t('new 3 positional', lambda: H.new('md5', b'', b''))
t('new 5 positional', lambda: H.new('md5', b'', 1, 2, 3))
t('unknown keyword', lambda: H.openssl_md5(spam=1))
t('xof no length', lambda: H.openssl_shake_128().digest())
t('xof 2 args', lambda: H.openssl_shake_128().digest(1, 2))
t('xof length kw', lambda: H.openssl_shake_128(b'x').hexdigest(length=4))
t('xof huge', lambda: H.openssl_shake_128().hexdigest(2**64))
t('unknown hash', lambda: type(_err(lambda: H.new('spam'))).__name__)
t('unknown is ValueError',
  lambda: issubclass(H.UnsupportedDigestmodError, ValueError))
t('HASH()', lambda: H.HASH())
t('HASH.__new__', lambda: H.HASH.__new__(H.HASH))
t('HASHXOF()', lambda: H.HASHXOF())
t('HASH immutable', lambda: setattr(H.HASH, 'value', 1))
t('HMAC immutable', lambda: setattr(H.HMAC, 'value', 1))
t('HASH repr', lambda: repr(H.openssl_sha256()).split(' @')[0])
t('HMAC repr', lambda: repr(H.hmac_new(b'k', digestmod='md5')).split(' @')[0])
t('HASH pickle', lambda: pickle.dumps(H.openssl_sha256()))
t('HMAC pickle', lambda: pickle.dumps(H.hmac_new(b'k', digestmod='md5')))
t('isinstance', lambda: (isinstance(H.openssl_shake_128(), H.HASH),
                         isinstance(H.openssl_md5(), H.HASHXOF)))
t('constructors', lambda: sorted(f.__name__ for f in H._constructors))
t('meth names', lambda: {'md5', 'sha1', 'sha256', 'sha3_256', 'shake_128',
                         'blake2b'} <= H.openssl_md_meth_names)
t('compare_digest', lambda: (H.compare_digest(b'a', b'a'),
                             H.compare_digest('a', 'b')))
t('compare_digest 3', lambda: H.compare_digest(b'', b'', b''))
t('fips', lambda: H.get_fips_mode())
t('gil', lambda: H._GIL_MINSIZE)



# The streaming path: past 1 MiB a hash object takes an OpenSSL context of
# its own.  A digest, a copy and more data after that point all agree with
# the one-shot digest of the same bytes.
_BIG = bytes(range(256)) * 4096 * 2            # 2 MiB
t('stream sha256', lambda: _stream(H.openssl_sha256, len(_BIG), 4096)
  .hexdigest() == H.openssl_sha256(_BIG).hexdigest())
t('stream copy', lambda: (lambda h: (lambda c: (c.update(b'x'), h.update(b'x'),
                                                c.hexdigest() == h.hexdigest()))
                          (h.copy()))(_stream(H.openssl_sha512, len(_BIG), 65536)))
t('stream shake', lambda: _stream(H.openssl_shake_256, len(_BIG), 8192)
  .hexdigest(40) == H.openssl_shake_256(_BIG).hexdigest(40))
t('stream md5 value', lambda: _stream(H.openssl_md5, len(_BIG), 4096)
  .hexdigest())

# ---------------------------------------------------------------- KDFs

t('pbkdf2', lambda: H.pbkdf2_hmac('sha256', b'password', b'salt', 1).hex())
t('pbkdf2 4096', lambda: H.pbkdf2_hmac('sha1', b'password', b'salt', 4096,
                                       dklen=20).hex())
t('pbkdf2 dklen None', lambda: len(H.pbkdf2_hmac('sha512', b'p', b's', 2,
                                                 None)))
t('pbkdf2 str password', lambda: H.pbkdf2_hmac('sha1', 'pass', b'salt', 1))
t('pbkdf2 iterations 0', lambda: H.pbkdf2_hmac('sha1', b'p', b's', 0))
t('pbkdf2 dklen 0', lambda: H.pbkdf2_hmac('sha1', b'p', b's', 1, 0))
t('pbkdf2 iterations huge', lambda: H.pbkdf2_hmac('sha1', b'p', b's', 2**64))
t('pbkdf2 iterations str', lambda: H.pbkdf2_hmac('sha1', b'p', b's', 'x'))
t('pbkdf2 6 positional', lambda: H.pbkdf2_hmac('sha1', b'p', b's', 1, 20, 3))
t('scrypt', lambda: H.scrypt(b'', salt=b'', n=16, r=1, p=1).hex())
t('scrypt dklen', lambda: H.scrypt(b'password', salt=b'NaCl', n=1024, r=8,
                                   p=16, dklen=16).hex())
t('scrypt r 0', lambda: H.scrypt(b'p', salt=b's', n=2, r=0, p=1))
t('scrypt n -1', lambda: H.scrypt(b'p', salt=b's', n=-1, r=1, p=1))
t('scrypt n huge', lambda: H.scrypt(b'p', salt=b's', n=2**64, r=1, p=1))
t('scrypt positional salt', lambda: H.scrypt(b'p', b's'))
t('scrypt no salt', lambda: H.scrypt(b'p', n=2, r=1, p=1))
t('scrypt no p', lambda: H.scrypt(b'p', salt=b's', n=2, r=1))

# ---------------------------------------------------------------- HMAC

t('hmac_digest', lambda: H.hmac_digest(b'key', b'msg', 'sha256').hex())
t('hmac_new', lambda: (lambda m: (m.name, m.digest_size, m.block_size,
                                  m.hexdigest()))(
    H.hmac_new(b'key', b'msg', digestmod=H.openssl_sha256)))
t('hmac digests', lambda: [H.hmac_new(b'k', b'm', digestmod=d).hexdigest()
                           for d in ('sha1', 'SHA256', 'sha384', 'sha3_256',
                                     'sha512_224', 'blake2b')])
t('hmac update copy', lambda: (lambda m: (lambda c: (c.update(b'2'),
                                                     m.hexdigest(),
                                                     c.hexdigest()))
                               (m.copy()))(H.hmac_new(b'k', b'1',
                                                      digestmod='md5')))
t('hmac update kw', lambda: (lambda m: (m.update(msg=b'x'), m.hexdigest()))(
    H.hmac_new(b'k', digestmod='sha1')))
t('hmac stream', lambda: _stream(lambda: H.hmac_new(b'k', digestmod='sha256'),
                                 len(_BIG), 4096).hexdigest()
  == H.hmac_digest(b'k', _BIG, 'sha256').hex())
t('hmac bad digestmod', lambda: H.hmac_new(b'k', digestmod=len))
t('hmac no digestmod', lambda: H.hmac_new(b'k'))
t('hmac shake', lambda: type(_err(lambda: H.hmac_new(
    b'k', digestmod='shake_128'))).__name__)
t('hmac 4 positional', lambda: H.hmac_new(b'k', b'm', 'sha1', 4))
t('hmac str key', lambda: H.hmac_new('k', digestmod='sha1'))
t('HMAC subclass', lambda: type('S', (H.HMAC,), {}))
t('hmac module', lambda: (hmac.new(b'key', b'msg', 'sha256').hexdigest(),
                          hmac.digest(b'key', b'msg', 'md5').hex(),
                          hmac.compare_digest(b'a', b'a')))
t('hmac module name', lambda: hmac.new(b'k', digestmod=hashlib.sha3_256).name)

# ---------------------------------------------------------------- _blake2

t('blake2b', lambda: B.blake2b(b'abc').hexdigest())
t('blake2s', lambda: B.blake2s(b'abc').hexdigest())
t('blake2b empty', lambda: B.blake2b().hexdigest())
t('blake2s keyed', lambda: B.blake2s(b'msg', key=b'k', salt=b's', person=b'p',
                                     digest_size=17).hexdigest())
t('blake2b tree', lambda: B.blake2b(
    b'foo', digest_size=10, key=b'k', salt=b's', person=b'p', fanout=2,
    depth=3, leaf_size=4, node_offset=5, node_depth=6, inner_size=7,
    last_node=True).hexdigest())
t('blake2s tree', lambda: B.blake2s(
    b'foo', digest_size=10, fanout=2, depth=3, leaf_size=4,
    node_offset=2**48 - 1, node_depth=6, inner_size=7).hexdigest())
t('blake2b key only', lambda: B.blake2b(key=b'k' * 64).hexdigest())
t('blake2b blocks', lambda: [B.blake2b(bytes(range(n % 256)) * (n // 256 + 1))
                             .hexdigest()[:16] for n in (127, 128, 129, 256)])
t('blake2s streamed', lambda: (lambda h: [h.update(bytes([i]) * i)
                                          for i in range(70)] and h.hexdigest())
  (B.blake2s()) == B.blake2s(b''.join(bytes([i]) * i
                                      for i in range(70))).hexdigest())
t('blake2 copy', lambda: (lambda h: (lambda c: (c.update(b'x'), h.hexdigest(),
                                                c.hexdigest()))
                          (h.copy()))(B.blake2b(b'a' * 200)))
t('blake2 attrs', lambda: [(h.name, h.digest_size, h.block_size) for h in
                           (B.blake2b(digest_size=20), B.blake2s())])
t('blake2 constants', lambda: (
    B.blake2b.SALT_SIZE, B.blake2b.PERSON_SIZE, B.blake2b.MAX_KEY_SIZE,
    B.blake2b.MAX_DIGEST_SIZE, B.blake2s.SALT_SIZE, B.blake2s.PERSON_SIZE,
    B.blake2s.MAX_KEY_SIZE, B.blake2s.MAX_DIGEST_SIZE, B.BLAKE2B_SALT_SIZE,
    B.BLAKE2S_MAX_DIGEST_SIZE, B._GIL_MINSIZE))
t('blake2 module', lambda: sorted(k for k in dir(B) if not k.startswith('_')))
t('blake2 type names', lambda: (B.blake2b.__module__, B.blake2b.__qualname__,
                                B.blake2b.__doc__, B.blake2s.update.__doc__))
t('blake2 digest_size 0', lambda: B.blake2b(digest_size=0))
t('blake2 digest_size 65', lambda: B.blake2b(digest_size=65))
t('blake2 digest_size huge', lambda: B.blake2b(digest_size=2**40))
t('blake2 digest_size str', lambda: B.blake2b(digest_size='a'))
t('blake2 salt', lambda: B.blake2b(salt=b'x' * 17))
t('blake2s person', lambda: B.blake2s(person=b'x' * 9))
t('blake2 key', lambda: B.blake2b(key=b'x' * 65))
t('blake2 key str', lambda: B.blake2b(key='a'))
t('blake2 fanout', lambda: B.blake2b(fanout=256))
t('blake2 depth', lambda: B.blake2b(depth=0))
t('blake2 leaf_size -1', lambda: B.blake2b(leaf_size=-1))
t('blake2 leaf_size 2**32', lambda: B.blake2b(leaf_size=2**32))
t('blake2 leaf_size 2**64', lambda: B.blake2b(leaf_size=2**64))
t('blake2b node_offset 2**64', lambda: B.blake2b(node_offset=2**64))
t('blake2s node_offset 2**48', lambda: B.blake2s(node_offset=2**48))
t('blake2 node_depth', lambda: B.blake2s(node_depth=-1))
t('blake2 inner_size', lambda: B.blake2b(inner_size=65))
t('blake2 order', lambda: B.blake2b('abc', digest_size=0, salt=b'x' * 17))
t('blake2 str data', lambda: B.blake2b(''))
t('blake2 None data', lambda: B.blake2b(None))
t('blake2 2 positional', lambda: B.blake2b(b'', b''))
t('blake2 dup', lambda: B.blake2b(b'', data=b''))
t('blake2 conflict', lambda: B.blake2b(data=b'', string=b''))
t('blake2 string', lambda: B.blake2s(string=b'abc').hexdigest())
t('blake2 unknown keyword', lambda: B.blake2b(spam=1))
t('blake2 update str', lambda: B.blake2b().update(''))
t('blake2 immutable', lambda: setattr(B.blake2b, 'x', 1))
t('blake2 subclass', lambda: type('S', (B.blake2b,), {}))
t('blake2 pickle', lambda: pickle.dumps(B.blake2b()))
t('blake2 reduce', lambda: B.blake2s().__reduce__())
t('blake2 __new__', lambda: B.blake2b.__new__(B.blake2b).hexdigest()[:16])

# ---------------------------------------------------------------- _md5 ...

_BUILTIN = (_md5.md5, _sha1.sha1, _sha2.sha224, _sha2.sha256, _sha2.sha384,
            _sha2.sha512, _sha3.sha3_224, _sha3.sha3_256, _sha3.sha3_384,
            _sha3.sha3_512)
t('builtin digests', lambda: [f(b'abc').hexdigest()[:16] for f in _BUILTIN])
t('builtin attrs', lambda: [(h.name, h.digest_size, h.block_size)
                            for h in (f() for f in _BUILTIN)])
t('sha3 sponge', lambda: [(h._capacity_bits, h._rate_bits, h._suffix) for h in
                          (_sha3.sha3_224(), _sha3.sha3_512(),
                           _sha3.shake_128(), _sha3.shake_256())])
t('shake', lambda: (_sha3.shake_128(b'x').hexdigest(5),
                    _sha3.shake_256(b'abc').digest(length=40).hex(),
                    _sha3.shake_128().digest_size))
t('builtin types', lambda: [(c.__module__, c.__name__) for c in (
    _md5.MD5Type, _sha1.SHA1Type, _sha2.SHA224Type, _sha2.SHA512Type,
    _sha3.sha3_256, _sha3.shake_256)])
t('builtin modules', lambda: [sorted(k for k in dir(m) if not k.startswith('__'))
                              for m in (_md5, _sha1, _sha2, _sha3)])
t('builtin docs', lambda: (_md5.md5.__doc__, _sha2.sha384.__doc__,
                           _sha3.sha3_224.__doc__, _sha3.shake_128.__doc__))
t('builtin copy', lambda: (lambda h: (h.copy().hexdigest(), h.update(b'b'),
                                      h.hexdigest(),
                                      type(h.copy()) is _sha2.SHA256Type))
  (_sha2.sha256(b'a')))
t('builtin not HASH', lambda: isinstance(_sha3.sha3_224(), H.HASH))
t('builtin 2 positional', lambda: _md5.md5(b'', b''))
t('sha3 2 positional', lambda: _sha3.sha3_256(b'', b''))
t('sha3 dup', lambda: _sha3.sha3_256(b'', data=b''))
t('builtin conflict', lambda: _sha2.sha384(data=b'', string=b''))
t('builtin None data', lambda: _sha1.sha1(None))
t('builtin str data', lambda: _md5.md5(''))
t('shake no length', lambda: _sha3.shake_128().digest())
t('shake length -1', lambda: _sha3.shake_128().hexdigest(-1))
t('shake length 2**29', lambda: _sha3.shake_128().hexdigest(2**29))
t('shake length 2**64', lambda: _sha3.shake_128().hexdigest(2**64))
t('MD5Type()', lambda: _md5.MD5Type())
t('SHA256Type.__new__', lambda: _sha2.SHA256Type.__new__(_sha2.SHA256Type))
t('sha3 instantiable', lambda: _sha3.sha3_224.__new__(_sha3.sha3_224)
  .hexdigest()[:16])
t('builtin immutable', lambda: setattr(_sha2.SHA256Type, 'x', 1))
t('builtin subclass', lambda: type('S', (_md5.MD5Type,), {}))
t('builtin pickle', lambda: pickle.dumps(_sha3.sha3_224()))

# ---------------------------------------------------------------- hashlib

t('algorithms_guaranteed', lambda: sorted(hashlib.algorithms_guaranteed))
t('algorithms_available', lambda: hashlib.algorithms_guaranteed
  <= hashlib.algorithms_available)
t('hashlib types', lambda: (type(hashlib.sha256()).__name__,
                            type(hashlib.shake_128()).__name__,
                            hashlib.blake2b is B.blake2b))
t('hashlib new blake2', lambda: hashlib.new('blake2b', b'x',
                                            digest_size=20).hexdigest())
t('hashlib new upper', lambda: hashlib.new('SHA512').name)
t('hashlib file_digest', lambda: hashlib.file_digest(
    io.BytesIO(b'abc'), 'sha256').hexdigest())
t('hashlib file_digest callable', lambda: hashlib.file_digest(
    io.BytesIO(b'abc'), hashlib.md5).hexdigest())
t('hashlib pbkdf2', lambda: hashlib.pbkdf2_hmac('sha256', b'pw', b'salt',
                                                1000).hex()[:16])


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'HASH immutable': "TypeError: cannot set 'value' attribute of immutable type '_hashlib.HASH'",
    'HASH pickle': "TypeError: cannot pickle '_hashlib.HASH' object",
    'HASH repr': "'<sha256 _hashlib.HASH object'",
    'HASH()': "TypeError: cannot create '_hashlib.HASH' instances",
    'HASH.__new__': "TypeError: cannot create '_hashlib.HASH' instances",
    'HASHXOF()': "TypeError: cannot create '_hashlib.HASHXOF' instances",
    'HMAC immutable': "TypeError: cannot set 'value' attribute of immutable type '_hashlib.HMAC'",
    'HMAC pickle': "TypeError: cannot pickle '_hashlib.HMAC' object",
    'HMAC repr': "'<md5 HMAC object'",
    'HMAC subclass': "TypeError: type '_hashlib.HMAC' is not an acceptable base type",
    'MD5Type()': "TypeError: cannot create '_md5.md5' instances",
    'None data': 'TypeError: object supporting the buffer API required',
    'SHA256Type.__new__': "TypeError: cannot create '_sha2.SHA256Type' instances",
    'algorithms_available': 'True',
    'algorithms_guaranteed': "['blake2b', 'blake2s', 'md5', 'sha1', 'sha224', 'sha256', 'sha384', 'sha3_224', 'sha3_256', 'sha3_384', 'sha3_512', 'sha512', 'shake_128', 'shake_256']",
    'blake2 2 positional': 'TypeError: blake2b() takes at most 1 positional argument (2 given)',
    'blake2 None data': 'TypeError: object supporting the buffer API required',
    'blake2 __new__': "'786a02f742015903'",
    'blake2 attrs': "[('blake2b', 20, 128), ('blake2s', 32, 64)]",
    'blake2 conflict': "TypeError: 'data' and 'string' are mutually exclusive and support for 'string' keyword parameter is slated for removal in a future version.",
    'blake2 constants': '(16, 16, 64, 64, 8, 8, 32, 32, 16, 32, 2048)',
    'blake2 copy': "(None, '932355851d75f09c18646a9da87c25e055bc57f113121ad1ec63d45e7a1d62ab9133f8b7d1d7de9e0afa784eb6a8a11d78683013d0a672611f17668d9577d209', '346949e79d1800b3bf522a873a6a4fe61c2b6623d348c4098693e1bafabd6a33c40ee3026a4b4f1e6e007850ab193a39b7b32b0a5d1f87f09a3562ebfd3ca73e')",
    'blake2 depth': 'ValueError: depth must be between 1 and 255',
    'blake2 digest_size 0': 'ValueError: digest_size for Blake2b must be between 1 and 64 bytes, here it is 0',
    'blake2 digest_size 65': 'ValueError: digest_size for Blake2b must be between 1 and 64 bytes, here it is 65',
    'blake2 digest_size huge': 'OverflowError: Python int too large to convert to C int',
    'blake2 digest_size str': "TypeError: 'str' object cannot be interpreted as an integer",
    'blake2 dup': "TypeError: argument for blake2b() given by name ('data') and position (1)",
    'blake2 fanout': 'ValueError: fanout must be between 0 and 255',
    'blake2 immutable': "TypeError: cannot set 'x' attribute of immutable type '_blake2.blake2b'",
    'blake2 inner_size': 'ValueError: inner_size must be between 0 and is 64',
    'blake2 key': 'ValueError: maximum key length is 64 bytes',
    'blake2 key str': "TypeError: a bytes-like object is required, not 'str'",
    'blake2 leaf_size -1': 'ValueError: Cannot convert negative int',
    'blake2 leaf_size 2**32': 'OverflowError: leaf_size is too large',
    'blake2 leaf_size 2**64': 'OverflowError: Python int too large for C unsigned long',
    'blake2 module': "['BLAKE2B_MAX_DIGEST_SIZE', 'BLAKE2B_MAX_KEY_SIZE', 'BLAKE2B_PERSON_SIZE', 'BLAKE2B_SALT_SIZE', 'BLAKE2S_MAX_DIGEST_SIZE', 'BLAKE2S_MAX_KEY_SIZE', 'BLAKE2S_PERSON_SIZE', 'BLAKE2S_SALT_SIZE', 'blake2b', 'blake2s']",
    'blake2 node_depth': 'ValueError: node_depth must be between 0 and 255',
    'blake2 order': 'ValueError: digest_size for Blake2b must be between 1 and 64 bytes, here it is 0',
    'blake2 pickle': "TypeError: cannot pickle '_blake2.blake2b' object",
    'blake2 reduce': "TypeError: cannot pickle 'blake2s' object",
    'blake2 salt': 'ValueError: maximum salt length is 16 bytes',
    'blake2 str data': 'TypeError: Strings must be encoded before hashing',
    'blake2 string': "'508c5e8c327c14e2e1a72ba34eeb452f37458b209ed63a294d999b4c86675982'",
    'blake2 subclass': "TypeError: type '_blake2.blake2b' is not an acceptable base type",
    'blake2 type names': '(\'_blake2\', \'blake2b\', \'Return a new BLAKE2b hash object.\', "Update this hash object\'s state with the provided bytes-like object.")',
    'blake2 unknown keyword': "TypeError: blake2b() got an unexpected keyword argument 'spam'",
    'blake2 update str': 'TypeError: Strings must be encoded before hashing',
    'blake2b': "'ba80a53f981c4d0d6a2797b69f12f6e94c212f14685ac4b74b12bb6fdbffa2d17d87c5392aab792dc252d5de4533cc9518d38aa8dbf1925ab92386edd4009923'",
    'blake2b blocks': "['b6292669ccd38d5f', '2319e3789c47e2da', 'f59711d44a031d5f', '786a02f742015903']",
    'blake2b empty': "'786a02f742015903c6c6fd852552d272912f4740e15847618a86e217f71f5419d25e1031afee585313896444934eb04b903a685b1448b755d56f701afe9be2ce'",
    'blake2b key only': "'5caefa9818315414d0d763300fc08c4c7c434a259b75c5ed814e97c313ab1b157276e5456967794c810cdbd0b5c5266503067a4a499d29615693e063b1b6afb9'",
    'blake2b node_offset 2**64': 'OverflowError: Python int too large for C unsigned long long',
    'blake2b tree': "'e9b4725ba282a20ff858'",
    'blake2s': "'508c5e8c327c14e2e1a72ba34eeb452f37458b209ed63a294d999b4c86675982'",
    'blake2s keyed': "'1f2c6ab46d07f727613b517016f2fb8eb1'",
    'blake2s node_offset 2**48': 'OverflowError: node_offset is too large',
    'blake2s person': 'ValueError: maximum person length is 8 bytes',
    'blake2s streamed': 'True',
    'blake2s tree': "'d7f765d73328abb4e869'",
    'builtin 2 positional': 'TypeError: md5() takes at most 1 positional argument (2 given)',
    'builtin None data': 'TypeError: object supporting the buffer API required',
    'builtin attrs': "[('md5', 16, 64), ('sha1', 20, 64), ('sha224', 28, 64), ('sha256', 32, 64), ('sha384', 48, 128), ('sha512', 64, 128), ('sha3_224', 28, 144), ('sha3_256', 32, 136), ('sha3_384', 48, 104), ('sha3_512', 64, 72)]",
    'builtin conflict': "TypeError: 'data' and 'string' are mutually exclusive and support for 'string' keyword parameter is slated for removal in a future version.",
    'builtin copy': "('ca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb', None, 'fb8e20fc2e4c3f248c60c39bd652f3c1347298bb977b8b4d5903b85055620603', True)",
    'builtin digests': "['900150983cd24fb0', 'a9993e364706816a', '23097d223405d822', 'ba7816bf8f01cfea', 'cb00753f45a35e8b', 'ddaf35a193617aba', 'e642824c3f8cf24a', '3a985da74fe225b2', 'ec01498288516fc9', 'b751850b1a57168a']",
    'builtin docs': "('Return a new MD5 hash object; optionally initialized with a string.', 'Return a new SHA-384 hash object; optionally initialized with a string.', 'sha3_224([data], *, usedforsecurity=True) -> SHA3 object\\n\\nReturn a new SHA3 hash object with a hashbit length of 28 bytes.', 'shake_128([data], *, usedforsecurity=True) -> SHAKE object\\n\\nReturn a new SHAKE hash object.')",
    'builtin immutable': "TypeError: cannot set 'x' attribute of immutable type '_sha2.SHA256Type'",
    'builtin modules': "[['MD5Type', '_GIL_MINSIZE', 'md5'], ['SHA1Type', '_GIL_MINSIZE', 'sha1'], ['SHA224Type', 'SHA256Type', 'SHA384Type', 'SHA512Type', '_GIL_MINSIZE', 'sha224', 'sha256', 'sha384', 'sha512'], ['_GIL_MINSIZE', 'implementation', 'sha3_224', 'sha3_256', 'sha3_384', 'sha3_512', 'shake_128', 'shake_256']]",
    'builtin not HASH': 'False',
    'builtin pickle': "TypeError: cannot pickle '_sha3.sha3_224' object",
    'builtin str data': 'TypeError: Strings must be encoded before hashing',
    'builtin subclass': "TypeError: type '_md5.md5' is not an acceptable base type",
    'builtin types': "[('_md5', 'md5'), ('_sha1', 'sha1'), ('_sha2', 'SHA224Type'), ('_sha2', 'SHA512Type'), ('_sha3', 'sha3_256'), ('_sha3', 'shake_256')]",
    'compare_digest': '(True, False)',
    'compare_digest 3': 'TypeError: compare_digest expected 2 arguments, got 3',
    'conflict': "TypeError: 'data' and 'string' are mutually exclusive and support for 'string' keyword parameter is slated for removal in a future version.",
    'constructors': "['openssl_md5', 'openssl_sha1', 'openssl_sha224', 'openssl_sha256', 'openssl_sha384', 'openssl_sha3_224', 'openssl_sha3_256', 'openssl_sha3_384', 'openssl_sha3_512', 'openssl_sha512', 'openssl_shake_128', 'openssl_shake_256']",
    'copy': "('86f7e437faa5a7fce15d1ddcb9eaeaea377667b8', None, 'da23614e02469a0d7c7bd1bdab5c9c474b1904dc')",
    'data kw': "'900150983cd24fb0d6963f7d28e17f72'",
    'dup': "TypeError: argument for openssl_md5() given by name ('data') and position (1)",
    'fips': '0',
    'gil': '2048',
    'hashlib file_digest': "'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'",
    'hashlib file_digest callable': "'900150983cd24fb0d6963f7d28e17f72'",
    'hashlib new blake2': "'04087cb4c58f389c80bef882e3392f1b3b0e9e3c'",
    'hashlib new upper': "'sha512'",
    'hashlib pbkdf2': "'0a38253555ce37f5'",
    'hashlib types': "('HASH', 'HASHXOF', True)",
    'hmac 4 positional': 'TypeError: hmac_new() takes at most 3 arguments (4 given)',
    'hmac bad digestmod': 'UnsupportedDigestmodError: Unsupported digestmod <built-in function len>',
    'hmac digests': "['772b71c8a2997e768be01d9711e4a4f34a24ef33', 'b60090e3052297aeb5a080889ce2fc4bca957e756faeb4df7d31800ca1e771ec', '847b8055f85f4c8db26b6225fe1cce69783466ffee767a97d6c865c388fcd2fddd4dc1b96acfb1fd5b6461adc8f07cd4', '1b92d4a22666154356c30c31595306c7db17a27a0fb02efae867f69018d3a876', '87c836fbbb142846a8484748c93c5817a9d5b4f2c5c6f298ca553017', 'cfb0a92a74f0b600e6364e352260f30542c6756729d397019f405ff4b128e0fcb1eb82f06c5939f207c87651772e60558be5cf77f1326bb566eb5fb5c1cc45f9']",
    'hmac module': "('2d93cbc1be167bcb1637a4a23cbff01a7878f0c50ee833954ea5221bb1b8c628', '18e3548c59ad40dd03907b7aeee71d67', True)",
    'hmac module name': "'hmac-sha3_256'",
    'hmac no digestmod': "TypeError: Missing required parameter 'digestmod'.",
    'hmac shake': "'ValueError'",
    'hmac str key': "TypeError: a bytes-like object is required, not 'str'",
    'hmac stream': 'True',
    'hmac update copy': "(None, '0b882217bbabd343d3f59e60872fe9c9', 'd0c56957ed30053721d9e820052d765f')",
    'hmac update kw': "(None, 'cb00131fcec602a8fc84413a2a70154d8c06a0d2')",
    'hmac_digest': "'2d93cbc1be167bcb1637a4a23cbff01a7878f0c50ee833954ea5221bb1b8c628'",
    'hmac_new': "('hmac-sha256', 32, 64, '2d93cbc1be167bcb1637a4a23cbff01a7878f0c50ee833954ea5221bb1b8c628')",
    'int data': 'TypeError: object supporting the buffer API required',
    'isinstance': '(True, False)',
    'md5': "'900150983cd24fb0d6963f7d28e17f72'",
    'md5 2 positional': 'TypeError: openssl_md5() takes at most 1 positional argument (2 given)',
    'md5 4 positional': 'TypeError: openssl_md5() takes at most 3 arguments (4 given)',
    'meth names': 'True',
    'new 3 positional': 'TypeError: new() takes at most 2 positional arguments (3 given)',
    'new 5 positional': 'TypeError: new() takes at most 4 arguments (5 given)',
    'new None data': 'TypeError: object supporting the buffer API required',
    'new None name': "TypeError: new() argument 'name' must be str, not None",
    'new SHA256': "'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'",
    'new dup': "TypeError: argument for new() given by name ('data') and position (2)",
    'new int name': "TypeError: new() argument 'name' must be str, not int",
    'new names': "('sha256', 'sha3_256', 'blake2b', 'sha512_224')",
    'pbkdf2': "'120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b'",
    'pbkdf2 4096': "'4b007901b765489abead49d926f721d065a429c1'",
    'pbkdf2 6 positional': 'TypeError: pbkdf2_hmac() takes at most 5 arguments (6 given)',
    'pbkdf2 dklen 0': 'ValueError: key length must be greater than 0.',
    'pbkdf2 dklen None': '64',
    'pbkdf2 iterations 0': 'ValueError: iteration value must be greater than 0.',
    'pbkdf2 iterations huge': 'OverflowError: Python int too large to convert to C long',
    'pbkdf2 iterations str': "TypeError: 'str' object cannot be interpreted as an integer",
    'pbkdf2 str password': "TypeError: a bytes-like object is required, not 'str'",
    'scrypt': "'77d6576238657b203b19ca42c18a0497f16b4844e3074ae8dfdffa3fede21442fcd0069ded0948f8326a753a0fc81f17e8d3e0fb2e0d3628cf35e20c38d18906'",
    'scrypt dklen': "'fdbabe1c9d3472007856e7190d01e9fe'",
    'scrypt n -1': 'ValueError: Cannot convert negative int',
    'scrypt n huge': 'OverflowError: Python int too large for C unsigned long',
    'scrypt no p': "TypeError: scrypt() missing required argument 'p' (pos 5)",
    'scrypt no salt': "TypeError: scrypt() missing required argument 'salt' (pos 2)",
    'scrypt positional salt': 'TypeError: scrypt() takes exactly 1 positional argument (2 given)',
    'scrypt r 0': 'ValueError: Invalid parameter combination for n, r, p, maxmem.',
    'sha1': "'a9993e364706816aba3e25717850c26c9cd0d89d'",
    'sha224': "'23097d223405d8228642a477bda255b32aadbce4bda0b3f7e36c9da7'",
    'sha256': "'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'",
    'sha3 2 positional': 'TypeError: sha3_224() takes at most 1 positional argument (2 given)',
    'sha3 dup': "TypeError: argument for sha3_224() given by name ('data') and position (1)",
    'sha3 instantiable': "'6b4e03423667dbb7'",
    'sha3 sponge': "[(448, 1152, b'\\x06'), (1024, 576, b'\\x06'), (256, 1344, b'\\x1f'), (512, 1088, b'\\x1f')]",
    'sha384': "'cb00753f45a35e8bb5a03d699ac65007272c32ab0eded1631a8b605a43ff5bed8086072ba1e7cc2358baeca134c825a7'",
    'sha3_224': "'e642824c3f8cf24ad09234ee7d3c766fc9a3a5168d0c94ad73b46fdf'",
    'sha3_512': "'b751850b1a57168a5693cd924b6b096e08f621827444f70d884f5d0240d2712e10e116e9192af3c91a7ec57647e3934057340b4cf408d5a56592f8274eec53f0'",
    'sha512': "'ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f'",
    'shake': "('e472c5e394', '483366601360a8771c6863080cc4114d8db44530f8f1e1ee4f94ea37e78b5739d5a15bef186a5386', 0)",
    'shake length -1': 'ValueError: Cannot convert negative int',
    'shake length 2**29': 'ValueError: length is too large',
    'shake length 2**64': 'OverflowError: Python int too large for C unsigned long',
    'shake no length': "TypeError: digest() missing required argument 'length' (pos 1)",
    'shake_128': "'5881092dd818bf5cf8a3ddb793fbcba74097d5c5'",
    'shake_256 0': "b''",
    'sizes': '[(16, 64), (28, 144), (0, 168), (32, 128)]',
    'str data': 'TypeError: Strings must be encoded before hashing',
    'stream copy': '(None, None, True)',
    'stream md5 value': "'db1f7d786f6e0317456fac1628349973'",
    'stream sha256': 'True',
    'stream shake': 'True',
    'string kw': "'900150983cd24fb0d6963f7d28e17f72'",
    'unknown hash': "'UnsupportedDigestmodError'",
    'unknown is ValueError': 'True',
    'unknown keyword': "TypeError: openssl_md5() got an unexpected keyword argument 'spam'",
    'update types': 'True',
    'usedforsecurity': "'900150983cd24fb0d6963f7d28e17f72'",
    'xof 2 args': 'TypeError: digest() takes at most 1 argument (2 given)',
    'xof huge': 'OverflowError: Python int too large to convert to C ssize_t',
    'xof length kw': "'e472c5e3'",
    'xof no length': "TypeError: digest() missing required argument 'length' (pos 1)",
}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)
