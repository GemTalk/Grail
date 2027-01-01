"
A compile-time error does not hide a syntax error further on, nor stop ast.parse
(issue #3254).
"
Class {
	#name : 'ErrorsAfterTheParseTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ErrorsAfterTheParseTestCase >> fixtureCheckCount [

	^ 485

]

{ #category : 'Grail-Fixture' }
ErrorsAfterTheParseTestCase >> fixtureModuleName [

	^ 'errors_after_the_parse'

]

{ #category : 'Grail-Fixture' }
ErrorsAfterTheParseTestCase >> fixturePath [

	^ 'tests/python/errors_after_the_parse.py'

]

{ #category : 'Grail-Fixture' }
ErrorsAfterTheParseTestCase >> fixtureResultsName [

	^ #'r'

]
