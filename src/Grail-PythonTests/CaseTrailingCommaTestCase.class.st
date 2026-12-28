"A case pattern that ends in a trailing comma, then the end of the line, is
CPython's invalid_case_block: ``expected ':''' at the newline (#3403).
``1,'' is a whole open sequence (maybe_sequence_pattern ends in an optional
comma), but Grail ended the sequence at a trailing comma only before a
colon or an ``if'', and otherwise parsed another element, which failed at
the newline as plain invalid syntax.

The test loads tests/python/case_trailing_comma.py and compares every check
with CPython's answer."
Class {
	#name : 'CaseTrailingCommaTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CaseTrailingCommaTestCase >> fixtureCheckCount [

	^ 31

]

{ #category : 'Grail-Fixture' }
CaseTrailingCommaTestCase >> fixtureModuleName [

	^ 'case_trailing_comma'

]

{ #category : 'Grail-Fixture' }
CaseTrailingCommaTestCase >> fixturePath [

	^ 'tests/python/case_trailing_comma.py'

]
