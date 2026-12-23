"
The names a __prepare__ mapping already holds lead the class __dict__, and a
class body's locals(), as CPython's do (#2841).  Grail took the __dict__
order from the body's statements, so such a name came after everything the
body bound.

The test loads tests/python/class_prepare_order.py and compares every check
with CPython's answer.
"
Class {
	#name : 'ClassPrepareOrderTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassPrepareOrderTestCase >> fixtureCheckCount [

	^ 23

]

{ #category : 'Grail-Fixture' }
ClassPrepareOrderTestCase >> fixtureModuleName [

	^ 'class_prepare_order'

]

{ #category : 'Grail-Fixture' }
ClassPrepareOrderTestCase >> fixturePath [

	^ 'tests/python/class_prepare_order.py'

]
