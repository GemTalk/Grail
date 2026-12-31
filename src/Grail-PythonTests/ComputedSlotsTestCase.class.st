"A __slots__ the compiler cannot read -- a name, a call, a comprehension -- lays
out its slots when the class statement runs, as a literal does (#2722).

The test loads tests/python/computed_slots.py and compares every check with
CPython's answer."
Class {
	#name : 'ComputedSlotsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ComputedSlotsTestCase >> fixtureCheckCount [

	^ 51

]

{ #category : 'Grail-Fixture' }
ComputedSlotsTestCase >> fixtureModuleName [

	^ 'computed_slots'

]

{ #category : 'Grail-Fixture' }
ComputedSlotsTestCase >> fixturePath [

	^ 'tests/python/computed_slots.py'

]
