"""Grail's _sha1: CPython's Modules/sha1module.c (3.14.8), computed by OpenSSL
(see _grail_builtin_hash)."""

import _grail_builtin_hash as _b

_GIL_MINSIZE = _b._GIL_MINSIZE

SHA1Type = _b.hash_type('_sha1', 'sha1')

sha1 = _b.constructor(
    '_sha1', 'sha1', SHA1Type, 'sha1',
    'Return a new SHA1 hash object; optionally initialized with a string.')

del _b
