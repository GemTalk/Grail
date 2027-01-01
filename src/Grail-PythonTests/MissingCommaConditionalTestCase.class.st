"
Tests for a missing comma before a conditional without its else (issue #4010),
in tests/python/missing_comma_conditional.py
(PythonParser >> ___lastTokenOfExpressionFrom___:).
"
Class {
	#name : 'MissingCommaConditionalTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MissingCommaConditionalTestCase >> fixtureCheckCount [

	^ 400

]

{ #category : 'Grail-Fixture' }
MissingCommaConditionalTestCase >> fixtureModuleName [

	^ 'missing_comma_conditional'

]

{ #category : 'Grail-Fixture' }
MissingCommaConditionalTestCase >> fixturePath [

	^ 'tests/python/missing_comma_conditional.py'

]

{ #category : 'Grail-Fixture' }
MissingCommaConditionalTestCase >> fixtureResultsName [

	^ #'r'

]
