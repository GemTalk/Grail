"A SyntaxError at a token the end of the input supplies -- the NEWLINE
ending eval or single input that has no newline of its own, or the
ENDMARKER -- is located as CPython locates it.  CPython gives such a token
no column, so it is on the last line read, and what its offsets are depends
on how the error is raised: 0 and 0 at a known location (``1 +'' as eval
input), the line's length and -1 at the last token read (``if x'' as single
input), 0 and the line's length from a token (``import'').  Grail placed all
of them one past the end of the last line, and the ENDMARKER on the line
after it (PythonParser >> ___signalAtEndOfInput___:message:offset:endOffset:).

The test loads tests/python/syntax_error_at_end_of_input.py and compares
every check with CPython's answer."
Class {
	#name : 'SyntaxErrorAtEndOfInputTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SyntaxErrorAtEndOfInputTestCase >> fixtureCheckCount [

	^ 85

]

{ #category : 'Grail-Fixture' }
SyntaxErrorAtEndOfInputTestCase >> fixtureModuleName [

	^ 'syntax_error_at_end_of_input'

]

{ #category : 'Grail-Fixture' }
SyntaxErrorAtEndOfInputTestCase >> fixturePath [

	^ 'tests/python/syntax_error_at_end_of_input.py'

]
