"Where two expressions stand side by side, CPython's error pass parses the
second with the error rules off, but a dictionary display raises its own
errors even so: ``1 {b: }'' is an error at the colon, ``expression expected
after dictionary key'' (#3605).  Grail said plain invalid syntax at the brace.

The test loads tests/python/dictionary_error_after_expression.py and compares
every check with CPython's answer."
Class {
	#name : 'DictionaryErrorAfterExpressionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DictionaryErrorAfterExpressionTestCase >> fixtureCheckCount [

	^ 44

]

{ #category : 'Grail-Fixture' }
DictionaryErrorAfterExpressionTestCase >> fixtureModuleName [

	^ 'dictionary_error_after_expression'

]

{ #category : 'Grail-Fixture' }
DictionaryErrorAfterExpressionTestCase >> fixturePath [

	^ 'tests/python/dictionary_error_after_expression.py'

]
