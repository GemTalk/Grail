"CPython's invalid_expression reads ``pass if a else c'' with c a simple
statement, and says that an expression was expected before the if.  An error
of its own in the condition or in c is the one raised, and with no statement
there the error is plain invalid syntax (#3735).  Where c reads to the end of
the input, a bracket never closed is the error (#3395).

The test loads tests/python/statement_before_if.py and compares every check
with CPython's answer."
Class {
	#name : 'StatementBeforeIfTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StatementBeforeIfTestCase >> fixtureCheckCount [

	^ 67

]

{ #category : 'Grail-Fixture' }
StatementBeforeIfTestCase >> fixtureModuleName [

	^ 'statement_before_if'

]

{ #category : 'Grail-Fixture' }
StatementBeforeIfTestCase >> fixturePath [

	^ 'tests/python/statement_before_if.py'

]
