"
An explicit call of a dunder goes on meaning what Python means by it after
Grail has remembered, for the receiver's class, what the name came to (#3377;
PyKnownCall).

The test loads tests/python/cached_dunder_calls.py and compares every check
with CPython's answer.
"
Class {
	#name : 'CachedDunderCallsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CachedDunderCallsTestCase >> fixtureCheckCount [

	^ 21

]

{ #category : 'Grail-Fixture' }
CachedDunderCallsTestCase >> fixtureModuleName [

	^ 'cached_dunder_calls'

]

{ #category : 'Grail-Fixture' }
CachedDunderCallsTestCase >> fixturePath [

	^ 'tests/python/cached_dunder_calls.py'

]
