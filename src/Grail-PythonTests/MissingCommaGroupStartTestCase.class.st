"A missing comma after a parenthesized expression is reported from inside
the parentheses, as CPython reports it: a group makes no node of its own, so
``f((x) y)'' starts at ``x''.  The missing-comma rule started at the head's
first token, the ``('', and tested that token, not the node, for a legacy
``print'', so ``f((print) y)'' got the comma hint CPython does not give
(#3128).

The test loads tests/python/missing_comma_group_start.py and compares every
check with CPython's answer."
Class {
	#name : 'MissingCommaGroupStartTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MissingCommaGroupStartTestCase >> fixtureCheckCount [

	^ 30

]

{ #category : 'Grail-Fixture' }
MissingCommaGroupStartTestCase >> fixtureModuleName [

	^ 'missing_comma_group_start'

]

{ #category : 'Grail-Fixture' }
MissingCommaGroupStartTestCase >> fixturePath [

	^ 'tests/python/missing_comma_group_start.py'

]
