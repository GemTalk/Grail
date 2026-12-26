"CPython reports a bracket the source leaves open only where its parse reads
that far: to the end of the input, or past the bracket's line.  Otherwise an
earlier syntax error stands, as ``x = = ('' is invalid syntax at the second
``=''.  Grail's tokenizer reported every unclosed bracket before the parse
began (#3244).

The test loads tests/python/unclosed_bracket_after_error.py and compares every
check with CPython's answer."
Class {
	#name : 'UnclosedBracketAfterErrorTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnclosedBracketAfterErrorTestCase >> fixtureCheckCount [

	^ 113

]

{ #category : 'Grail-Fixture' }
UnclosedBracketAfterErrorTestCase >> fixtureModuleName [

	^ 'unclosed_bracket_after_error'

]

{ #category : 'Grail-Fixture' }
UnclosedBracketAfterErrorTestCase >> fixturePath [

	^ 'tests/python/unclosed_bracket_after_error.py'

]
