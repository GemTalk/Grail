"
Tests for where ``Invalid star expression'' is reported (issue #3939), in
tests/python/star_expression_location.py (PythonParser >>
___lastTokenReadBefore___:).
"
Class {
	#name : 'StarExpressionLocationTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StarExpressionLocationTestCase >> fixtureCheckCount [

	^ 331

]

{ #category : 'Grail-Fixture' }
StarExpressionLocationTestCase >> fixtureModuleName [

	^ 'star_expression_location'

]

{ #category : 'Grail-Fixture' }
StarExpressionLocationTestCase >> fixturePath [

	^ 'tests/python/star_expression_location.py'

]

{ #category : 'Grail-Fixture' }
StarExpressionLocationTestCase >> fixtureResultsName [

	^ #'r'

]
