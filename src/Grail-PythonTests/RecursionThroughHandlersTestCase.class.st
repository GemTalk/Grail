"
A handler on every level of a recursion sends the exception on, or raises
another: a with statement, a raise in an except clause, an except* or a finally.
It goes any number of levels, and a runaway recursion raises RecursionError
(#3642).  Either one ended the session (BaseException class >>
___atItsTry___:).

The test loads tests/python/recursion_through_handlers.py and compares every
check with CPython's answer.
"
Class {
	#name : 'RecursionThroughHandlersTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RecursionThroughHandlersTestCase >> fixtureCheckCount [

	^ 76

]

{ #category : 'Grail-Fixture' }
RecursionThroughHandlersTestCase >> fixtureModuleName [

	^ 'recursion_through_handlers'

]

{ #category : 'Grail-Fixture' }
RecursionThroughHandlersTestCase >> fixturePath [

	^ 'tests/python/recursion_through_handlers.py'

]
