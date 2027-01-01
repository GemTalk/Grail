"
A super() call goes on meaning what Python means by it after Grail has
remembered what it found (#2809; PyKnownCall class >> noteSuper:from:of:name:).

The test loads tests/python/cached_super_calls.py and compares every check with
CPython's answer.
"
Class {
	#name : 'CachedSuperCallsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CachedSuperCallsTestCase >> fixtureCheckCount [

	^ 23

]

{ #category : 'Grail-Fixture' }
CachedSuperCallsTestCase >> fixtureModuleName [

	^ 'cached_super_calls'

]

{ #category : 'Grail-Fixture' }
CachedSuperCallsTestCase >> fixturePath [

	^ 'tests/python/cached_super_calls.py'

]
