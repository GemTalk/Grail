"hashlib's backends answer as CPython's do (#1432): _hashlib over GemStone's
OpenSSL, _blake2 (RFC 7693, the full parameter block), and the builtin _md5,
_sha1, _sha2 and _sha3 -- digests, names, sizes, copies, streaming past the
1 MiB threshold, pbkdf2_hmac and scrypt, HMAC, and the C modules' argument
errors and their messages.

The test loads tests/python/hashlib_backends.py and compares every check with
CPython's answer."
Class {
	#name : 'HashlibBackendsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
HashlibBackendsTestCase >> fixtureCheckCount [

	^ 167

]

{ #category : 'Grail-Fixture' }
HashlibBackendsTestCase >> fixtureModuleName [

	^ 'hashlib_backends'

]

{ #category : 'Grail-Fixture' }
HashlibBackendsTestCase >> fixturePath [

	^ 'tests/python/hashlib_backends.py'

]

{ #category : 'Grail-Fixture' }
HashlibBackendsTestCase >> fixtureResultsName [

	^ #'r'

]
