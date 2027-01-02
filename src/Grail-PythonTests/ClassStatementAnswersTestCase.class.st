"
__class_getitem__ and __init_subclass__ bind the class when an instance is asked
(#4030), a class left with no base has object (#2663), and a class made by calling
type() lists an attribute named new.

The test loads tests/python/class_statement_answers.py and compares every check with CPython's answer.
"
Class {
	#name : 'ClassStatementAnswersTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassStatementAnswersTestCase >> fixtureCheckCount [

	^ 3

]

{ #category : 'Grail-Fixture' }
ClassStatementAnswersTestCase >> fixtureModuleName [

	^ 'class_statement_answers'

]

{ #category : 'Grail-Fixture' }
ClassStatementAnswersTestCase >> fixturePath [

	^ 'tests/python/class_statement_answers.py'

]
