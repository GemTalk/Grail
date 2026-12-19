"A parse that fails at a DEDENT is IndentationError: unexpected unindent, as
CPython reports it, where Grail said ``invalid syntax''.  It is placed where
CPython's tokenizer stands, with end_offset -1: after the indentation of the
line the DEDENT returns to, or after the last character of the last line
read when the input ends there (PythonParser >>
___signalUnexpectedUnindentAt___:).

The test loads tests/python/syntax_unexpected_unindent.py and compares
every check with CPython's answer."
Class {
	#name : 'SyntaxUnexpectedUnindentTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SyntaxUnexpectedUnindentTestCase >> fixtureCheckCount [

	^ 34

]

{ #category : 'Grail-Fixture' }
SyntaxUnexpectedUnindentTestCase >> fixtureModuleName [

	^ 'syntax_unexpected_unindent'

]

{ #category : 'Grail-Fixture' }
SyntaxUnexpectedUnindentTestCase >> fixturePath [

	^ 'tests/python/syntax_unexpected_unindent.py'

]
