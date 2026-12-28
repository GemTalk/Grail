"A bracket the source never closes has CPython's SyntaxError.text: the
bracket's line without its newline when anything follows that line, even a
blank line or a comment (``y = (\nz\n'' has text 'y = ('), and the line
with its newline when it is the source's last (#3347).  Grail kept the
newline in every case.

The test loads tests/python/unclosed_bracket_text.py and compares every
check with CPython's answer."
Class {
	#name : 'UnclosedBracketTextTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnclosedBracketTextTestCase >> fixtureCheckCount [

	^ 36

]

{ #category : 'Grail-Fixture' }
UnclosedBracketTextTestCase >> fixtureModuleName [

	^ 'unclosed_bracket_text'

]

{ #category : 'Grail-Fixture' }
UnclosedBracketTextTestCase >> fixturePath [

	^ 'tests/python/unclosed_bracket_text.py'

]
