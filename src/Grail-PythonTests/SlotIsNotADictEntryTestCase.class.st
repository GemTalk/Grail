"A slot and a __dict__ entry of the same name are two values (#3716), and
``obj.__dict__ = d'' replaces the attributes of an instance of a class over any
built-in.

The test loads tests/python/slot_is_not_a_dict_entry.py and compares every check with
CPython's answer."
Class {
	#name : 'SlotIsNotADictEntryTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SlotIsNotADictEntryTestCase >> fixtureCheckCount [

	^ 115

]

{ #category : 'Grail-Fixture' }
SlotIsNotADictEntryTestCase >> fixtureModuleName [

	^ 'slot_is_not_a_dict_entry'

]

{ #category : 'Grail-Fixture' }
SlotIsNotADictEntryTestCase >> fixturePath [

	^ 'tests/python/slot_is_not_a_dict_entry.py'

]

{ #category : 'Grail-Fixture' }
SlotIsNotADictEntryTestCase >> fixtureResultsName [

	^ #'r'

]
