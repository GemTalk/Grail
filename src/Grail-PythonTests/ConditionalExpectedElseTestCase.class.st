"A conditional whose condition fails after a prefix that parses, reported
as CPython reports it: ``expected 'else' after 'if' expression'' from the
body to the longest prefix of the condition that parses as a disjunction,
when the token after that prefix is neither an else nor a colon.  ``y = a if
b + else c'' is over ``a if b''.  Grail raised plain invalid syntax where its
parse of the whole condition failed (#3225).

The test loads tests/python/conditional_expected_else.py and compares every
check with CPython's answer."
Class {
	#name : 'ConditionalExpectedElseTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ConditionalExpectedElseTestCase >> fixtureCheckCount [

	^ 81

]

{ #category : 'Grail-Fixture' }
ConditionalExpectedElseTestCase >> fixtureModuleName [

	^ 'conditional_expected_else'

]

{ #category : 'Grail-Fixture' }
ConditionalExpectedElseTestCase >> fixturePath [

	^ 'tests/python/conditional_expected_else.py'

]
