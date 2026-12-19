"inspect.signature binds what the call takes, and nothing else.

signature(o.m) kept ``self'' when m was under functools.wraps, lru_cache or
contextmanager, so mock.patch.object(o, 'm', autospec=True) refused a correct
call.  A function with no parameters had a signature that bound any arguments,
so an autospec of one refused nothing (src/python/stdlib/inspect.py,
_signature_bound_method and _declares_no_parameters).

The test loads tests/python/signature_binds_like_the_call.py and compares every
check with CPython's answer."
Class {
	#name : 'SignatureBindsLikeTheCallTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SignatureBindsLikeTheCallTestCase >> fixtureCheckCount [

	^ 267

]

{ #category : 'Grail-Fixture' }
SignatureBindsLikeTheCallTestCase >> fixtureModuleName [

	^ 'signaturebindslikethecall'

]

{ #category : 'Grail-Fixture' }
SignatureBindsLikeTheCallTestCase >> fixturePath [

	^ 'tests/python/signature_binds_like_the_call.py'

]
