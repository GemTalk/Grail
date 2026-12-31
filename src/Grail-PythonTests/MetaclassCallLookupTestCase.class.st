"What calling a class runs when it has a metaclass, and when that is looked up
(#3747).

The test loads tests/python/metaclass_call_lookup.py and compares every check
with CPython's answer."
Class {
	#name : 'MetaclassCallLookupTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MetaclassCallLookupTestCase >> fixtureCheckCount [

	^ 24

]

{ #category : 'Grail-Fixture' }
MetaclassCallLookupTestCase >> fixtureModuleName [

	^ 'metaclass_call_lookup'

]

{ #category : 'Grail-Fixture' }
MetaclassCallLookupTestCase >> fixturePath [

	^ 'tests/python/metaclass_call_lookup.py'

]
