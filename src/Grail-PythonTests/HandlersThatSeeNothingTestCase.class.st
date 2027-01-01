"
An except clause that cannot look at the exception it takes skips the traceback
and the bookkeeping (ExceptHandlerAst >> ___cannotSeeItsException___), unless
somebody else can see that exception (BaseException class >> ___isSeen___:).

The test loads tests/python/handlers_that_see_nothing.py and compares every check
with CPython's answer.
"
Class {
	#name : 'HandlersThatSeeNothingTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
HandlersThatSeeNothingTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
HandlersThatSeeNothingTestCase >> fixtureModuleName [

	^ 'handlers_that_see_nothing'

]

{ #category : 'Grail-Fixture' }
HandlersThatSeeNothingTestCase >> fixturePath [

	^ 'tests/python/handlers_that_see_nothing.py'

]
