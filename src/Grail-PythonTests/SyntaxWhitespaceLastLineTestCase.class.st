"A last line of only whitespace, with no newline, is indented in eval,
single and func_type input, as CPython's lexer reads it (PythonTokenizer >>
tokenizeLine): deeper than the open block it is an unexpected indent, at a
block's column it leaves that block open at the end of single input, and
between levels it does not match one.  Grail read it as blank.

The test loads tests/python/syntax_whitespace_last_line.py and compares
every check with CPython's answer."
Class {
	#name : 'SyntaxWhitespaceLastLineTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SyntaxWhitespaceLastLineTestCase >> fixtureCheckCount [

	^ 68

]

{ #category : 'Grail-Fixture' }
SyntaxWhitespaceLastLineTestCase >> fixtureModuleName [

	^ 'syntax_whitespace_last_line'

]

{ #category : 'Grail-Fixture' }
SyntaxWhitespaceLastLineTestCase >> fixturePath [

	^ 'tests/python/syntax_whitespace_last_line.py'

]
