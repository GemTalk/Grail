"
Tests for the errors after a statement that is a tuple without
parentheses (issue #4057), in tests/python/errors_after_tuple.py
(PythonParser >> ___signalErrorAfterTuple___:).
"
Class {
	#name : 'ErrorsAfterTupleTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ErrorsAfterTupleTestCase >> fixtureCheckCount [

	^ 285

]

{ #category : 'Grail-Fixture' }
ErrorsAfterTupleTestCase >> fixtureModuleName [

	^ 'errors_after_tuple'

]

{ #category : 'Grail-Fixture' }
ErrorsAfterTupleTestCase >> fixturePath [

	^ 'tests/python/errors_after_tuple.py'

]

{ #category : 'Grail-Fixture' }
ErrorsAfterTupleTestCase >> fixtureResultsName [

	^ #'r'

]
