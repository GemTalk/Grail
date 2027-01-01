"
ast.parse answers a class body's private names as the source has them, and not
mangled as the compiler sees them (issue #3467).
"
Class {
	#name : 'AstNamesAsWrittenTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AstNamesAsWrittenTestCase >> fixtureCheckCount [

	^ 121

]

{ #category : 'Grail-Fixture' }
AstNamesAsWrittenTestCase >> fixtureModuleName [

	^ 'ast_names_as_written'

]

{ #category : 'Grail-Fixture' }
AstNamesAsWrittenTestCase >> fixturePath [

	^ 'tests/python/ast_names_as_written.py'

]

{ #category : 'Grail-Fixture' }
AstNamesAsWrittenTestCase >> fixtureResultsName [

	^ #'r'

]
