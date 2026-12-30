"__slots__ bound in an if, a loop, a try or a with, by +=, by an unpack or a
chained assignment lays out its slots, as a plain assignment does (#3717).

The test loads tests/python/slots_bound_in_a_block.py and compares every check with
CPython's answer."
Class {
	#name : 'SlotsBoundInABlockTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SlotsBoundInABlockTestCase >> fixtureCheckCount [

	^ 41

]

{ #category : 'Grail-Fixture' }
SlotsBoundInABlockTestCase >> fixtureModuleName [

	^ 'slots_bound_in_a_block'

]

{ #category : 'Grail-Fixture' }
SlotsBoundInABlockTestCase >> fixturePath [

	^ 'tests/python/slots_bound_in_a_block.py'

]
