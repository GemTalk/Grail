"
Tests for errors CPython names only when the rest of their rule parses
(issue #3345), in tests/python/rules_read_to_their_end.py
(PythonParser >> ___refuseParenthesizedParameters___:annotated:,
___refuseDictComprehensionOf___:).
"
Class {
	#name : 'RulesReadToTheirEndTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RulesReadToTheirEndTestCase >> fixtureCheckCount [

	^ 394

]

{ #category : 'Grail-Fixture' }
RulesReadToTheirEndTestCase >> fixtureModuleName [

	^ 'rules_read_to_their_end'

]

{ #category : 'Grail-Fixture' }
RulesReadToTheirEndTestCase >> fixturePath [

	^ 'tests/python/rules_read_to_their_end.py'

]

{ #category : 'Grail-Fixture' }
RulesReadToTheirEndTestCase >> fixtureResultsName [

	^ #'r'

]
