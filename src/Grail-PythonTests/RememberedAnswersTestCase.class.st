"
What Grail remembers about a class -- where o.x = v puts its value (#1440), what
isinstance() answers, which names an instance has not -- goes on being what
Python says after the class changes.

The test loads tests/python/remembered_answers.py and compares every check with
CPython's answer.
"
Class {
	#name : 'RememberedAnswersTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RememberedAnswersTestCase >> fixtureCheckCount [

	^ 16

]

{ #category : 'Grail-Fixture' }
RememberedAnswersTestCase >> fixtureModuleName [

	^ 'remembered_answers'

]

{ #category : 'Grail-Fixture' }
RememberedAnswersTestCase >> fixturePath [

	^ 'tests/python/remembered_answers.py'

]
