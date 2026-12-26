"Errors in a with statement's items, reported where CPython reports them.
When the parenthesized items list does not parse and neither does the plain
form, CPython's error is the list's own message, then the plain form's, and
otherwise the generic error at the furthest token it read: ``with (a as b
-): pass'' is invalid syntax at the ``-'', where Grail reported the ``as''
(#3220).  After an ``as'', a target that does not end at a comma, ``)'' or
``:'' is read as an expression, which brings the missing-comma hint inside
the parentheses.

The test loads tests/python/with_items_error_position.py and compares every
check with CPython's answer."
Class {
	#name : 'WithItemsErrorPositionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
WithItemsErrorPositionTestCase >> fixtureCheckCount [

	^ 72

]

{ #category : 'Grail-Fixture' }
WithItemsErrorPositionTestCase >> fixtureModuleName [

	^ 'with_items_error_position'

]

{ #category : 'Grail-Fixture' }
WithItemsErrorPositionTestCase >> fixturePath [

	^ 'tests/python/with_items_error_position.py'

]
