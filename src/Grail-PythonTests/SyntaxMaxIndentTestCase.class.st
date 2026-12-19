"Indentation deeper than 99 levels is an IndentationError, 'too many levels of
indentation', located at the start of the line that goes too deep, as CPython's
lexer (MAXINDENT) reports it.

The test loads tests/python/syntax_max_indent.py and compares every check with
CPython's answer."
Class {
	#name : 'SyntaxMaxIndentTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SyntaxMaxIndentTestCase >> fixtureCheckCount [

	^ 8

]

{ #category : 'Grail-Fixture' }
SyntaxMaxIndentTestCase >> fixtureModuleName [

	^ 'syntax_max_indent'

]

{ #category : 'Grail-Fixture' }
SyntaxMaxIndentTestCase >> fixturePath [

	^ 'tests/python/syntax_max_indent.py'

]
