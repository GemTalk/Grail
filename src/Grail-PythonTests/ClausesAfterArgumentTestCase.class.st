"
Tests for a comprehension's clauses after an argument (issues #3947 and
#3948), in tests/python/clauses_after_argument.py (PythonParser >>
parseCallArgList: and ___signalGeneratorArgumentFrom___:).
"
Class {
	#name : 'ClausesAfterArgumentTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClausesAfterArgumentTestCase >> fixtureCheckCount [

	^ 424

]

{ #category : 'Grail-Fixture' }
ClausesAfterArgumentTestCase >> fixtureModuleName [

	^ 'clauses_after_argument'

]

{ #category : 'Grail-Fixture' }
ClausesAfterArgumentTestCase >> fixturePath [

	^ 'tests/python/clauses_after_argument.py'

]

{ #category : 'Grail-Fixture' }
ClausesAfterArgumentTestCase >> fixtureResultsName [

	^ #'r'

]
