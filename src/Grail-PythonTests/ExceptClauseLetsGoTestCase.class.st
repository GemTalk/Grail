"
A function defined in an except clause does not keep the exceptions of that
clause alive: the one it caught, and the one being handled outside it.

The test loads tests/python/except_clause_lets_go.py and compares every check
with CPython's answer.
"
Class {
	#name : 'ExceptClauseLetsGoTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExceptClauseLetsGoTestCase >> fixtureCheckCount [

	^ 3

]

{ #category : 'Grail-Fixture' }
ExceptClauseLetsGoTestCase >> fixtureModuleName [

	^ 'except_clause_lets_go'

]

{ #category : 'Grail-Fixture' }
ExceptClauseLetsGoTestCase >> fixturePath [

	^ 'tests/python/except_clause_lets_go.py'

]

{ #category : 'Grail-Fixture' }
ExceptClauseLetsGoTestCase >> fixtureResultsName [

	^ #'r'

]
