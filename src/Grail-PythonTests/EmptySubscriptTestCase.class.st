"
Tests for an empty subscript (issue #3513), in
tests/python/empty_subscript.py (PythonParser >> parsePrimary and
___tokenReadPast___:).
"
Class {
	#name : 'EmptySubscriptTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
EmptySubscriptTestCase >> fixtureCheckCount [

	^ 398

]

{ #category : 'Grail-Fixture' }
EmptySubscriptTestCase >> fixtureModuleName [

	^ 'empty_subscript'

]

{ #category : 'Grail-Fixture' }
EmptySubscriptTestCase >> fixturePath [

	^ 'tests/python/empty_subscript.py'

]

{ #category : 'Grail-Fixture' }
EmptySubscriptTestCase >> fixtureResultsName [

	^ #'r'

]
