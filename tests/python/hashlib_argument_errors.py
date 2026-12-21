"""hashlib refuses what CPython refuses, when CPython refuses it.

Grail's hashlib was native, and was permissive where CPython is not: an
unknown algorithm made a hash object that failed only when asked for its
digest, so ``hmac.new(key, digestmod='unknown')`` succeeded; a str was hashed
as its UTF-8; and an int sent #asByteArray, a Smalltalk MessageNotUnderstood
that no ``except`` catches and that ended the whole run.  hashlib.new also
consults ``__builtin_constructor_cache`` for a name it has no algorithm for,
as CPython's hashlib.py does (test_hmac's test_with_fallback).

It is now CPython's own hashlib.py over Python ports of the C modules (#1432),
which hashlib_backends.py checks in detail; these checks stay as the
hashlib-level view of the same refusals.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import array
import hashlib
import hmac
import sys

r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


t('new upper', lambda: hashlib.new('SHA256').name)
t('new mixed case', lambda: hashlib.new('Sha1').name)
t('new sha3 upper', lambda: hashlib.new('SHA3_256'))
t('new unknown', lambda: hashlib.new('unknown'))
t('new unknown with data', lambda: hashlib.new('unknown', b'x'))
t('new int name', lambda: hashlib.new(1234))
t('new None name', lambda: hashlib.new(None))
t('md5 None', lambda: hashlib.md5(None))
t('md5 int', lambda: hashlib.md5(1))
t('md5 str', lambda: hashlib.md5('abc'))
t('md5 bytearray', lambda: hashlib.md5(bytearray(b'ab')).hexdigest())
t('md5 memoryview', lambda: hashlib.md5(memoryview(b'ab')).hexdigest())
t('md5 array', lambda: hashlib.md5(array.array('b', [1, 2])).hexdigest())
t('update None', lambda: hashlib.sha256().update(None))
t('update int', lambda: hashlib.sha256().update(1))
t('update float', lambda: hashlib.sha256().update(1.5))
t('update list', lambda: hashlib.sha256().update([1]))
t('update str', lambda: hashlib.sha256().update('msg'))
t('update bytearray', lambda: hashlib.sha256(b'a').digest() == hashlib.sha256(bytearray(b'a')).digest())
t('hmac unknown', lambda: hmac.new(b'k', b'm', digestmod='unknown'))
t('hmac.digest unknown', lambda: hmac.digest(b'k', b'm', 'unknown'))
t('hmac int msg', lambda: hmac.new(b'k', 1, digestmod='sha256'))
t('hmac str msg', lambda: hmac.new(b'k', 'm', digestmod='sha256'))
t('cache is a dict', lambda: type(getattr(hashlib, '__builtin_constructor_cache')).__name__)


def with_cached(thunk):
    cache = getattr(hashlib, '__builtin_constructor_cache')
    cache['grail_fixture_alias'] = hashlib.sha256
    try:
        return thunk()
    finally:
        cache.pop('grail_fixture_alias')


t('cache fallback', lambda: with_cached(
    lambda: hashlib.new('grail_fixture_alias', b'x').hexdigest() == hashlib.sha256(b'x').hexdigest()))
t('cache fallback keywords', lambda: with_cached(
    lambda: hashlib.new('grail_fixture_alias', data=b'x', usedforsecurity=False).name))
t('cache fallback hmac', lambda: with_cached(
    lambda: hmac.digest(b'key', b'message', 'grail_fixture_alias').hex()))
t('cache left empty', lambda: 'grail_fixture_alias' in getattr(hashlib, '__builtin_constructor_cache'))


EXPECTED = {
    'cache fallback': 'True',
    'cache fallback hmac': "'6e9ef29b75fffc5b7abae527d58fdadb2fe42e7219011976917343065f58ed4a'",
    'cache fallback keywords': "'sha256'",
    'cache is a dict': "'dict'",
    'cache left empty': 'False',
    'hmac int msg': 'TypeError: object supporting the buffer API required',
    'hmac str msg': 'TypeError: Strings must be encoded before hashing',
    'hmac unknown': 'ValueError: unsupported hash type unknown',
    'hmac.digest unknown': 'ValueError: unsupported hash type unknown',
    'md5 None': 'TypeError: object supporting the buffer API required',
    'md5 array': "'0cb988d042a7f28dd5fe2b55b3f5ac7a'",
    'md5 bytearray': "'187ef4436122d1cc2f40dc2b92f0eba0'",
    'md5 int': 'TypeError: object supporting the buffer API required',
    'md5 memoryview': "'187ef4436122d1cc2f40dc2b92f0eba0'",
    'md5 str': 'TypeError: Strings must be encoded before hashing',
    'new None name': "TypeError: new() argument 'name' must be str, not None",
    'new int name': "TypeError: new() argument 'name' must be str, not int",
    'new mixed case': "'sha1'",
    'new sha3 upper': 'ValueError: unsupported hash type SHA3_256',
    'new unknown': 'ValueError: unsupported hash type unknown',
    'new unknown with data': 'ValueError: unsupported hash type unknown',
    'new upper': "'sha256'",
    'update None': 'TypeError: object supporting the buffer API required',
    'update bytearray': 'True',
    'update float': 'TypeError: object supporting the buffer API required',
    'update int': 'TypeError: object supporting the buffer API required',
    'update list': 'TypeError: object supporting the buffer API required',
    'update str': 'TypeError: Strings must be encoded before hashing',
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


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
