"A string literal followed by another expression inside brackets is
``invalid syntax. Perhaps you forgot a comma?'', as any other expression is.
The parser tries the rule for a string its inner quotes ended early first,
and when that rule did not apply it left the parse where its own attempt
stopped, so the missing-comma rule could not find the string and the error
was plain ``invalid syntax'' (#3069).

The test loads tests/python/missing_comma_after_string.py and compares every
check with CPython's answer."
Class {
	#name : 'MissingCommaAfterStringTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MissingCommaAfterStringTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
MissingCommaAfterStringTestCase >> fixtureModuleName [

	^ 'missing_comma_after_string'

]

{ #category : 'Grail-Fixture' }
MissingCommaAfterStringTestCase >> fixturePath [

	^ 'tests/python/missing_comma_after_string.py'

]
