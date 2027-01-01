"
Tests for ``f(True=1'' with the bracket never closed (issue #3502), in
tests/python/equals_in_unclosed_bracket.py (PythonParser >>
___errorRulesReadToTheEndAfter___:).
"
Class {
	#name : 'EqualsInUnclosedBracketTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
EqualsInUnclosedBracketTestCase >> fixtureCheckCount [

	^ 321

]

{ #category : 'Grail-Fixture' }
EqualsInUnclosedBracketTestCase >> fixtureModuleName [

	^ 'equals_in_unclosed_bracket'

]

{ #category : 'Grail-Fixture' }
EqualsInUnclosedBracketTestCase >> fixturePath [

	^ 'tests/python/equals_in_unclosed_bracket.py'

]

{ #category : 'Grail-Fixture' }
EqualsInUnclosedBracketTestCase >> fixtureResultsName [

	^ #'r'

]
