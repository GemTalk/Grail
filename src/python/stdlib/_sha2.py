"""Grail's _sha2: CPython's Modules/sha2module.c (3.14.8), computed by OpenSSL
(see _grail_builtin_hash)."""

import _grail_builtin_hash as _b

_GIL_MINSIZE = _b._GIL_MINSIZE

SHA224Type = _b.hash_type('_sha2', 'SHA224Type')
SHA256Type = _b.hash_type('_sha2', 'SHA256Type')
SHA384Type = _b.hash_type('_sha2', 'SHA384Type')
SHA512Type = _b.hash_type('_sha2', 'SHA512Type')

_DOC = 'Return a new SHA-%d hash object; optionally initialized with a string.'

sha224 = _b.constructor('_sha2', 'sha224', SHA224Type, 'sha224', _DOC % 224)
sha256 = _b.constructor('_sha2', 'sha256', SHA256Type, 'sha256', _DOC % 256)
sha384 = _b.constructor('_sha2', 'sha384', SHA384Type, 'sha384', _DOC % 384)
sha512 = _b.constructor('_sha2', 'sha512', SHA512Type, 'sha512', _DOC % 512)

del _DOC

del _b
