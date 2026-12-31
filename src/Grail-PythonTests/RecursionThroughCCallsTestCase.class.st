"
A runaway recursion that calls a C extension at each level raises
RecursionError, and the session goes on (#3645).  An overflow inside the C call
ended it (CPythonShim >> ___reserveStack___: and ___checkStackReserve___).

The test loads tests/python/recursion_through_c_calls.py and compares every
check with CPython's answer.
"
Class {
	#name : 'RecursionThroughCCallsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RecursionThroughCCallsTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
RecursionThroughCCallsTestCase >> fixtureModuleName [

	^ 'recursion_through_c_calls'

]

{ #category : 'Grail-Fixture' }
RecursionThroughCCallsTestCase >> fixturePath [

	^ 'tests/python/recursion_through_c_calls.py'

]
