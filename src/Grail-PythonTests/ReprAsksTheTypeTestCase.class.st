"
repr(x) is type(x).__repr__(x): not what x has under the name, nor what its
__getattribute__ answers, and for a class not what its body binds (#4150).

The test loads tests/python/repr_asks_the_type.py and compares every check with
CPython's answer.
"
Class {
	#name : 'ReprAsksTheTypeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ReprAsksTheTypeTestCase >> fixtureCheckCount [

	^ 4

]

{ #category : 'Grail-Fixture' }
ReprAsksTheTypeTestCase >> fixtureModuleName [

	^ 'repr_asks_the_type'

]

{ #category : 'Grail-Fixture' }
ReprAsksTheTypeTestCase >> fixturePath [

	^ 'tests/python/repr_asks_the_type.py'

]
