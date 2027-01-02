"
throw() into a generator that waits in yield from, or a coroutine that waits in
await: the traceback, the context and the object that arrives are CPython's
(#4120).
"
Class {
	#name : 'ThrowIntoDelegationTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ThrowIntoDelegationTestCase >> fixtureCheckCount [

	^ 49

]

{ #category : 'Grail-Fixture' }
ThrowIntoDelegationTestCase >> fixtureModuleName [

	^ 'throw_into_delegation'

]

{ #category : 'Grail-Fixture' }
ThrowIntoDelegationTestCase >> fixturePath [

	^ 'tests/python/throw_into_delegation.py'

]

{ #category : 'Grail-Fixture' }
ThrowIntoDelegationTestCase >> fixtureResultsName [

	^ #'r'

]
