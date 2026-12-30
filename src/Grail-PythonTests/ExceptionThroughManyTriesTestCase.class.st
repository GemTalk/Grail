"
An exception passes any number of try statements, and a runaway recursion
through them raises RecursionError (#3458).  Either one ended the session
(PyLazyExceptSelector >> ___passOn___:).

The test loads tests/python/exception_through_many_tries.py and compares every
check with CPython's answer.
"
Class {
	#name : 'ExceptionThroughManyTriesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExceptionThroughManyTriesTestCase >> fixtureCheckCount [

	^ 40

]

{ #category : 'Grail-Fixture' }
ExceptionThroughManyTriesTestCase >> fixtureModuleName [

	^ 'exception_through_many_tries'

]

{ #category : 'Grail-Fixture' }
ExceptionThroughManyTriesTestCase >> fixturePath [

	^ 'tests/python/exception_through_many_tries.py'

]
