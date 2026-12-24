"A callable's slots inherited from object are qualified by the type that
defines them, and inspect.signature reads that type's text: a function's
``__eq__'' is ``object.__eq__ (self, value, /)'', and a built-in method bound
to an object is named after the object's type, with the defining type's
signature (#3104).

The test loads tests/python/inherited_slot_signatures.py and compares every
check with CPython's answer."
Class {
	#name : 'InheritedSlotSignaturesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
InheritedSlotSignaturesTestCase >> fixtureCheckCount [

	^ 224

]

{ #category : 'Grail-Fixture' }
InheritedSlotSignaturesTestCase >> fixtureModuleName [

	^ 'inherited_slot_signatures'

]

{ #category : 'Grail-Fixture' }
InheritedSlotSignaturesTestCase >> fixturePath [

	^ 'tests/python/inherited_slot_signatures.py'

]
