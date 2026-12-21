"""Grail's _sha3: CPython's Modules/sha3module.c (3.14.8), computed by OpenSSL
(see _grail_builtin_hash)."""

import _grail_builtin_hash as _b

_GIL_MINSIZE = _b._GIL_MINSIZE

implementation = 'HACL'

_SHA3_DOC = ('%s([data], *, usedforsecurity=True) -> SHA3 object\n\n'
             'Return a new SHA3 hash object with a hashbit length of %d bytes.')
_SHAKE_DOC = ('%s([data], *, usedforsecurity=True) -> SHAKE object\n\n'
              'Return a new SHAKE hash object.')


def _sha3(name, size):
    return _b.hash_type('_sha3', name, _b.SHA3, {
        '__new__': _b.SHA3.__new__, '__doc__': _SHA3_DOC % (name, size)})


def _shake(name):
    return _b.hash_type('_sha3', name, _b.SHAKE, {
        '__new__': _b.SHA3.__new__, '__doc__': _SHAKE_DOC % name})


sha3_224 = _sha3('sha3_224', 28)
sha3_256 = _sha3('sha3_256', 32)
sha3_384 = _sha3('sha3_384', 48)
sha3_512 = _sha3('sha3_512', 64)
shake_128 = _shake('shake_128')
shake_256 = _shake('shake_256')

del _sha3, _shake, _SHA3_DOC, _SHAKE_DOC, _b
