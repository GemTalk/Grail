"A SyntaxError on the last line of exec input has text ending in a newline.

CPython ends exec input in a newline whether or not it does, and a
SyntaxError's text is the line it is on, so ``exec('a b')'' raises with text
'a b\n'; eval and single input keep 'a b' (PythonParser class >>
___execInputText___:evalInput:).  And a block missing at the end of the
input is reported after the last character of the last line, as CPython
reports it (PythonParser >> ___raiseIndentedBlockExpected___:at:).

The test loads tests/python/syntax_error_text_on_last_line.py and compares
every check with CPython's answer."
Class {
	#name : 'SyntaxErrorTextOnLastLineTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SyntaxErrorTextOnLastLineTestCase >> fixtureCheckCount [

	^ 49

]

{ #category : 'Grail-Fixture' }
SyntaxErrorTextOnLastLineTestCase >> fixtureModuleName [

	^ 'syntax_error_text_on_last_line'

]

{ #category : 'Grail-Fixture' }
SyntaxErrorTextOnLastLineTestCase >> fixturePath [

	^ 'tests/python/syntax_error_text_on_last_line.py'

]
