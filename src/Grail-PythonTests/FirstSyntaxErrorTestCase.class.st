"
The SyntaxError reported for a source with more than one, in the order CPython's parser, symbol table and compiler find them (#3518, #3528, #3529, #3273, #3579), and where an async statement starts.
"
Class {
	#name : 'FirstSyntaxErrorTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FirstSyntaxErrorTestCase >> fixtureCheckCount [

	^ 1185

]

{ #category : 'Grail-Fixture' }
FirstSyntaxErrorTestCase >> fixtureModuleName [

	^ 'first_syntax_error'

]

{ #category : 'Grail-Fixture' }
FirstSyntaxErrorTestCase >> fixturePath [

	^ 'tests/python/first_syntax_error.py'

]

{ #category : 'Grail-Fixture' }
FirstSyntaxErrorTestCase >> fixtureResultsName [

	^ #'r'

]
