"
A syntax error before one of the tokenizer's is the one reported, as in CPython (#4089)
"
Class {
	#name : 'TokenizerErrorOrderTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TokenizerErrorOrderTestCase >> fixtureCheckCount [

	^ 277

]

{ #category : 'Grail-Fixture' }
TokenizerErrorOrderTestCase >> fixtureModuleName [

	^ 'tokenizer_error_order'

]

{ #category : 'Grail-Fixture' }
TokenizerErrorOrderTestCase >> fixturePath [

	^ 'tests/python/tokenizer_error_order.py'

]

{ #category : 'Grail-Fixture' }
TokenizerErrorOrderTestCase >> fixtureResultsName [

	^ #'r'

]
