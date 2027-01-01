"
Tests for syntax errors inside nested starred items, and the time they take to
find (issue #3759), in tests/python/nested_star_errors.py.  Each ``*'' operand
that failed was read twice more, and so was every operand inside it
(PythonParser >> ___starExpressionErrorAt___:).
"
Class {
	#name : 'NestedStarErrorsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NestedStarErrorsTestCase >> fixtureCheckCount [

	^ 409

]

{ #category : 'Grail-Fixture' }
NestedStarErrorsTestCase >> fixtureModuleName [

	^ 'nested_star_errors'

]

{ #category : 'Grail-Fixture' }
NestedStarErrorsTestCase >> fixturePath [

	^ 'tests/python/nested_star_errors.py'

]

{ #category : 'Grail-Fixture' }
NestedStarErrorsTestCase >> fixtureResultsName [

	^ #'r'

]
