"type.__or__ and type.__ror__ are type's slot wrappers, as in CPython (#2887):
read off type or a metaclass, called unbound with a class, bound by __get__,
and usable as a class's __new__ (test_inspect
test_signature_on_class_with_new).  A metaclass's own __or__ and __ror__
answer before type's, ``int | C'' calls C's metaclass's __ror__ first, and a
TypeError about a class names its metaclass.

The test loads tests/python/type_or_slot_wrapper.py and compares every check
with CPython's answer."
Class {
	#name : 'TypeOrSlotWrapperTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TypeOrSlotWrapperTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
TypeOrSlotWrapperTestCase >> fixtureModuleName [

	^ 'type_or_slot_wrapper'

]

{ #category : 'Grail-Fixture' }
TypeOrSlotWrapperTestCase >> fixturePath [

	^ 'tests/python/type_or_slot_wrapper.py'

]

{ #category : 'Grail-Fixture' }
TypeOrSlotWrapperTestCase >> fixtureResultsName [

	^ #'r'

]
