"The repr of a set that contains itself (#3731), an instance __dict__ with a key
that is not a string (#3732) and the AttributeError of an unset slot (#3306).

The test loads tests/python/set_repr_unset_slot_dict_key.py and compares every
check with CPython's answer."
Class {
	#name : 'SetReprUnsetSlotDictKeyTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SetReprUnsetSlotDictKeyTestCase >> fixtureCheckCount [

	^ 29

]

{ #category : 'Grail-Fixture' }
SetReprUnsetSlotDictKeyTestCase >> fixtureModuleName [

	^ 'set_repr_unset_slot_dict_key'

]

{ #category : 'Grail-Fixture' }
SetReprUnsetSlotDictKeyTestCase >> fixturePath [

	^ 'tests/python/set_repr_unset_slot_dict_key.py'

]
