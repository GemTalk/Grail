"
A syntax error's text and columns come from the line it starts on, as CPython
"
Class {
	#name : 'SyntaxErrorLineTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SyntaxErrorLineTestCase >> fixtureCheckCount [

	^ 162

]

{ #category : 'Grail-Fixture' }
SyntaxErrorLineTestCase >> fixtureModuleName [

	^ 'syntax_error_line'

]

{ #category : 'Grail-Fixture' }
SyntaxErrorLineTestCase >> fixturePath [

	^ 'tests/python/syntax_error_line.py'

]

{ #category : 'Grail-Fixture' }
SyntaxErrorLineTestCase >> fixtureResultsName [

	^ #'r'

]
