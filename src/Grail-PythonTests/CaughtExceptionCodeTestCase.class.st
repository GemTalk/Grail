"
A traceback through a def whose try or with caught the exception names that
def's own code object (issue #1771).
"
Class {
	#name : 'CaughtExceptionCodeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CaughtExceptionCodeTestCase >> fixtureCheckCount [

	^ 25

]

{ #category : 'Grail-Fixture' }
CaughtExceptionCodeTestCase >> fixtureModuleName [

	^ 'caught_exception_code'

]

{ #category : 'Grail-Fixture' }
CaughtExceptionCodeTestCase >> fixturePath [

	^ 'tests/python/caught_exception_code.py'

]

{ #category : 'Grail-Fixture' }
CaughtExceptionCodeTestCase >> fixtureResultsName [

	^ #'r'

]
