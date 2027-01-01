"What __exit__ of the native context managers answers (#3959)."
Class {
	#name : 'ExitAnswersNoneTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExitAnswersNoneTestCase >> fixtureCheckCount [

	^ 17

]

{ #category : 'Grail-Fixture' }
ExitAnswersNoneTestCase >> fixtureModuleName [

	^ 'exit_answers_none'

]

{ #category : 'Grail-Fixture' }
ExitAnswersNoneTestCase >> fixturePath [

	^ 'tests/python/exit_answers_none.py'

]
