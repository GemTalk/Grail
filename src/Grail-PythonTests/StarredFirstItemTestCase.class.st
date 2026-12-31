"CPython's error rules read the first item in a bracket as a
starred_expression, so an error in the operand of its ``*'' is named:
``[*a if b]'' is the conditional with no else, and ``[*a y]'' the missing
comma (#3259).  Grail said plain invalid syntax after the operand.

The test loads tests/python/starred_first_item.py and compares every check
with CPython's answer."
Class {
	#name : 'StarredFirstItemTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StarredFirstItemTestCase >> fixtureCheckCount [

	^ 79

]

{ #category : 'Grail-Fixture' }
StarredFirstItemTestCase >> fixtureModuleName [

	^ 'starred_first_item'

]

{ #category : 'Grail-Fixture' }
StarredFirstItemTestCase >> fixturePath [

	^ 'tests/python/starred_first_item.py'

]
