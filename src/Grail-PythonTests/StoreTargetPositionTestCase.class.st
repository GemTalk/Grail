"A failing store or delete is blamed on its target, as CPython blames
STORE_ATTR, STORE_SUBSCR, DELETE_ATTR and DELETE_SUBSCR: ``h.x = 1'' that
raises underlines ``h.x''.  Grail blamed the statement's position instead --
the whole line, the right-hand side or the receiver alone, depending on the
arm and the statement.  An augmented assignment's read and store are blamed
on the target and its operation on the whole statement (#3086).

The test loads tests/python/store_target_position.py and compares every
check with CPython's answer."
Class {
	#name : 'StoreTargetPositionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StoreTargetPositionTestCase >> fixtureCheckCount [

	^ 27

]

{ #category : 'Grail-Fixture' }
StoreTargetPositionTestCase >> fixtureModuleName [

	^ 'store_target_position'

]

{ #category : 'Grail-Fixture' }
StoreTargetPositionTestCase >> fixturePath [

	^ 'tests/python/store_target_position.py'

]
