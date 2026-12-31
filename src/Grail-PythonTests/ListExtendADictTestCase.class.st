"list.extend, += and list.__init__ take the keys of a dict, not its values, and
the errors of a bytearray's items are CPython's.

The test loads tests/python/list_extend_a_dict.py and compares every
check with CPython's answer."
Class {
	#name : 'ListExtendADictTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ListExtendADictTestCase >> fixtureCheckCount [

	^ 17

]

{ #category : 'Grail-Fixture' }
ListExtendADictTestCase >> fixtureModuleName [

	^ 'list_extend_a_dict'

]

{ #category : 'Grail-Fixture' }
ListExtendADictTestCase >> fixturePath [

	^ 'tests/python/list_extend_a_dict.py'

]
