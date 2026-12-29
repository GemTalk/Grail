"A statement that opens with ``type'' and a name but is no alias is invalid
syntax at the token after the name, where CPython's type_alias rule read on
looking for ``['' or ``='': ``type a, b'' is at the comma.  Grail looked at
that token without noting it as read, so its error stood on the name (#3535).

The test loads tests/python/type_statement_location.py and compares every
check with CPython's answer."
Class {
	#name : 'TypeStatementLocationTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TypeStatementLocationTestCase >> fixtureCheckCount [

	^ 38

]

{ #category : 'Grail-Fixture' }
TypeStatementLocationTestCase >> fixtureModuleName [

	^ 'type_statement_location'

]

{ #category : 'Grail-Fixture' }
TypeStatementLocationTestCase >> fixturePath [

	^ 'tests/python/type_statement_location.py'

]
