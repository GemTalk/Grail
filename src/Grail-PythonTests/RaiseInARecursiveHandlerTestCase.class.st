"
An exception raised in an except clause of a recursive function has none of the
handled exception's frames on its traceback (#3684; BaseException >>
___buildFramesWalk___... and ___tryOfHandlerAt___:in:).

The test loads tests/python/raise_in_a_recursive_handler.py and compares every
check with CPython's answer.
"
Class {
	#name : 'RaiseInARecursiveHandlerTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RaiseInARecursiveHandlerTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
RaiseInARecursiveHandlerTestCase >> fixtureModuleName [

	^ 'raise_in_a_recursive_handler'

]

{ #category : 'Grail-Fixture' }
RaiseInARecursiveHandlerTestCase >> fixturePath [

	^ 'tests/python/raise_in_a_recursive_handler.py'

]
