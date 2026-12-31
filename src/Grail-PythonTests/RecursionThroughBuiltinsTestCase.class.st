"
A runaway recursion that runs out of stack inside a builtin raises
RecursionError (#3834).  Handlers in the builtins answered a default for the
overflow (BaseException class >> ___passStackOverflow___:).

The test loads tests/python/recursion_through_builtins.py and compares every
check with CPython's answer.
"
Class {
	#name : 'RecursionThroughBuiltinsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RecursionThroughBuiltinsTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
RecursionThroughBuiltinsTestCase >> fixtureModuleName [

	^ 'recursion_through_builtins'

]

{ #category : 'Grail-Fixture' }
RecursionThroughBuiltinsTestCase >> fixturePath [

	^ 'tests/python/recursion_through_builtins.py'

]
