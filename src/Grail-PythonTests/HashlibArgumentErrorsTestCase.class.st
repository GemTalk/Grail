"hashlib refuses what CPython refuses, when CPython refuses it: an unknown
algorithm at construction, a str or a non-buffer as data (a TypeError, where
an int was a Smalltalk MessageNotUnderstood no except could catch), and a name
it has no algorithm for is looked up in __builtin_constructor_cache.

The test loads tests/python/hashlib_argument_errors.py and compares every check
with CPython's answer."
Class {
	#name : 'HashlibArgumentErrorsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
HashlibArgumentErrorsTestCase >> fixtureCheckCount [

	^ 28

]

{ #category : 'Grail-Fixture' }
HashlibArgumentErrorsTestCase >> fixtureModuleName [

	^ 'hashlib_argument_errors'

]

{ #category : 'Grail-Fixture' }
HashlibArgumentErrorsTestCase >> fixturePath [

	^ 'tests/python/hashlib_argument_errors.py'

]

{ #category : 'Grail-Fixture' }
HashlibArgumentErrorsTestCase >> fixtureResultsName [

	^ #'r'

]
