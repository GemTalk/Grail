"``code.co_freevars'' is sorted by code point, as CPython sorts it, not by
GemStone's string collation, which ignores case (CallAst class >>
___freeVariableNamesFor___:, #2821).  The closure cells follow the same
order, so they still line up with the names.

The test loads tests/python/code_freevars_order.py and compares every check
with CPython's answer."
Class {
	#name : 'CodeFreevarsOrderTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CodeFreevarsOrderTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
CodeFreevarsOrderTestCase >> fixtureModuleName [

	^ 'code_freevars_order'

]

{ #category : 'Grail-Fixture' }
CodeFreevarsOrderTestCase >> fixturePath [

	^ 'tests/python/code_freevars_order.py'

]
