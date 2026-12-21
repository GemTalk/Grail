"""Grail's _md5: CPython's Modules/md5module.c (3.14.8), computed by OpenSSL
(see _grail_builtin_hash)."""

import _grail_builtin_hash as _b

_GIL_MINSIZE = _b._GIL_MINSIZE

MD5Type = _b.hash_type('_md5', 'md5')

md5 = _b.constructor(
    '_md5', 'md5', MD5Type, 'md5',
    'Return a new MD5 hash object; optionally initialized with a string.')

del _b
