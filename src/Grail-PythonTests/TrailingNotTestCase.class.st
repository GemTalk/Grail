"
Tests for an open bracket after a trailing not (issue #4023), in
tests/python/trailing_not.py (PythonParser >> peekComparisonOp).
"
Class {
	#name : 'TrailingNotTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TrailingNotTestCase >> fixtureCheckCount [

	^ 264

]

{ #category : 'Grail-Fixture' }
TrailingNotTestCase >> fixtureModuleName [

	^ 'trailing_not'

]

{ #category : 'Grail-Fixture' }
TrailingNotTestCase >> fixturePath [

	^ 'tests/python/trailing_not.py'

]

{ #category : 'Grail-Fixture' }
TrailingNotTestCase >> fixtureResultsName [

	^ #'r'

]
