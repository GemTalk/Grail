"The range of ``Missing parentheses in call to 'print''' runs over as many
operands as parse, and a comma after them, as CPython's star_expressions
takes them (#3503).  Grail stopped at the first when they did not all parse.

The test loads tests/python/print_hint_range.py and compares every check
with CPython's answer."
Class {
	#name : 'PrintHintRangeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PrintHintRangeTestCase >> fixtureCheckCount [

	^ 31

]

{ #category : 'Grail-Fixture' }
PrintHintRangeTestCase >> fixtureModuleName [

	^ 'print_hint_range'

]

{ #category : 'Grail-Fixture' }
PrintHintRangeTestCase >> fixturePath [

	^ 'tests/python/print_hint_range.py'

]
