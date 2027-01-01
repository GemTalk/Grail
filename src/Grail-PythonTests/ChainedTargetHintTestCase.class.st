"
Tests for ``x = a or b = 1'' (issue #3978), in
tests/python/chained_target_hint.py (PythonParser >>
___checkEqualsAfterFirstTarget___:).
"
Class {
	#name : 'ChainedTargetHintTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ChainedTargetHintTestCase >> fixtureCheckCount [

	^ 302

]

{ #category : 'Grail-Fixture' }
ChainedTargetHintTestCase >> fixtureModuleName [

	^ 'chained_target_hint'

]

{ #category : 'Grail-Fixture' }
ChainedTargetHintTestCase >> fixturePath [

	^ 'tests/python/chained_target_hint.py'

]

{ #category : 'Grail-Fixture' }
ChainedTargetHintTestCase >> fixtureResultsName [

	^ #'r'

]
