"
A method call goes on meaning what Python means by it after Grail has
remembered, for the receiver's class, what the name came to (#3379;
PyKnownCall).

The test loads tests/python/cached_method_calls.py and compares every check
with CPython's answer.
"
Class {
	#name : 'CachedMethodCallsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CachedMethodCallsTestCase >> fixtureCheckCount [

	^ 67

]

{ #category : 'Grail-Fixture' }
CachedMethodCallsTestCase >> fixtureModuleName [

	^ 'cached_method_calls'

]

{ #category : 'Grail-Fixture' }
CachedMethodCallsTestCase >> fixturePath [

	^ 'tests/python/cached_method_calls.py'

]
