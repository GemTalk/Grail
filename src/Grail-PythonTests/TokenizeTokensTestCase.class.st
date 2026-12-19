"tokenize produces CPython's tokens: CPython 3.14's tokenize.py and token.py
over _tokenize.py, the C module _tokenize rewritten in Python.  Comments and NL
tokens, INDENT/DEDENT, f-string and t-string tokens, columns in characters,
the C lexer's errors, encodings, untokenize and tabnanny.

The test loads tests/python/tokenize_tokens.py and compares every check with
CPython's answer."
Class {
	#name : 'TokenizeTokensTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TokenizeTokensTestCase >> fixtureCheckCount [

	^ 27

]

{ #category : 'Grail-Fixture' }
TokenizeTokensTestCase >> fixtureModuleName [

	^ 'tokenize_tokens'

]

{ #category : 'Grail-Fixture' }
TokenizeTokensTestCase >> fixturePath [

	^ 'tests/python/tokenize_tokens.py'

]
