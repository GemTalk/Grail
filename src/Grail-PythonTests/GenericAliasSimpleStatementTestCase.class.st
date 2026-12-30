"A type alias with type parameters is a simple statement, so it may follow a
``;'' or stand as a one-line suite: ``x = 1; type A[T] = list[T]''.  The parser
rewrote an alias's parameters into their scope only at the start of a line, and
refused the rest as unsupported (#3542).

The test loads tests/python/generic_alias_simple_statement.py and compares every
check with CPython's answer."
Class {
	#name : 'GenericAliasSimpleStatementTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GenericAliasSimpleStatementTestCase >> fixtureCheckCount [

	^ 54

]

{ #category : 'Grail-Fixture' }
GenericAliasSimpleStatementTestCase >> fixtureModuleName [

	^ 'generic_alias_simple_statement'

]

{ #category : 'Grail-Fixture' }
GenericAliasSimpleStatementTestCase >> fixturePath [

	^ 'tests/python/generic_alias_simple_statement.py'

]
