"A class's __setattr__ read through the class is object's slot wrapper, as in
CPython (#3169): ``C.__setattr__ is object.__setattr__'' for a class that
defines none, with signature (self, name, value, /).  Called on a class, object's
__setattr__ refuses it, whether called directly or read into a variable first.
object's __delattr__ does not yet: type.__delattr__ is still the same handle,
and deleting through it from a class is legal.

The test loads tests/python/class_setattr_slot_wrapper.py and compares every
check with CPython's answer."
Class {
	#name : 'ClassSetattrSlotWrapperTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassSetattrSlotWrapperTestCase >> fixtureCheckCount [

	^ 73

]

{ #category : 'Grail-Fixture' }
ClassSetattrSlotWrapperTestCase >> fixtureModuleName [

	^ 'class_setattr_slot_wrapper'

]

{ #category : 'Grail-Fixture' }
ClassSetattrSlotWrapperTestCase >> fixturePath [

	^ 'tests/python/class_setattr_slot_wrapper.py'

]
