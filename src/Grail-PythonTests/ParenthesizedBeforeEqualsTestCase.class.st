"
Tests for ``f((True)=1)'' (issue #3977), in
tests/python/parenthesized_before_equals.py (PythonParser >>
___startsWithExcludedAtom___: and parseCallArgList).
"
Class {
	#name : 'ParenthesizedBeforeEqualsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ParenthesizedBeforeEqualsTestCase >> fixtureCheckCount [

	^ 264

]

{ #category : 'Grail-Fixture' }
ParenthesizedBeforeEqualsTestCase >> fixtureModuleName [

	^ 'parenthesized_before_equals'

]

{ #category : 'Grail-Fixture' }
ParenthesizedBeforeEqualsTestCase >> fixturePath [

	^ 'tests/python/parenthesized_before_equals.py'

]

{ #category : 'Grail-Fixture' }
ParenthesizedBeforeEqualsTestCase >> fixtureResultsName [

	^ #'r'

]
