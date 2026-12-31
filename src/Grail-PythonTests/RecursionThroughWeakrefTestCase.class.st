"
A runaway recursion that makes a weak reference on every level raises
RecursionError, and the objects it made are freed (#3324).  Handlers on the way
answered a default for the stack overflow (BaseException class >>
___passStackOverflow___:).

The test loads tests/python/recursion_through_weakref.py and compares every
check with CPython's answer.
"
Class {
	#name : 'RecursionThroughWeakrefTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RecursionThroughWeakrefTestCase >> fixtureCheckCount [

	^ 4

]

{ #category : 'Grail-Fixture' }
RecursionThroughWeakrefTestCase >> fixtureModuleName [

	^ 'recursion_through_weakref'

]

{ #category : 'Grail-Fixture' }
RecursionThroughWeakrefTestCase >> fixturePath [

	^ 'tests/python/recursion_through_weakref.py'

]
