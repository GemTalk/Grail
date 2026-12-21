"A __slots__ name in a subclass shadows what a base defines under that name
(#2627): read off the class, it is the slot's member descriptor, not the
base's method or property, so a slot implements an abstract property and the
class can be instantiated.  A definition below the slot still wins over it.

The test loads tests/python/slots_over_base_attribute.py and compares every
check with CPython's answer."
Class {
	#name : 'SlotsOverBaseAttributeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SlotsOverBaseAttributeTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
SlotsOverBaseAttributeTestCase >> fixtureModuleName [

	^ 'slots_over_base_attribute'

]

{ #category : 'Grail-Fixture' }
SlotsOverBaseAttributeTestCase >> fixturePath [

	^ 'tests/python/slots_over_base_attribute.py'

]
