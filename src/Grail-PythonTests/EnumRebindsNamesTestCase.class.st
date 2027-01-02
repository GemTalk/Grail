"An enum body may bind a name again when a function or descriptor replaces a
function: ``b = deco(b)'', a property and its setter (#2653).  Grail refused
every name bound twice.

The test loads tests/python/enum_rebinds_names.py and compares every check with CPython's
answer."
Class {
	#name : 'EnumRebindsNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
EnumRebindsNamesTestCase >> fixtureCheckCount [

	^ 23

]

{ #category : 'Grail-Fixture' }
EnumRebindsNamesTestCase >> fixtureModuleName [

	^ 'enum_rebinds_names'

]

{ #category : 'Grail-Fixture' }
EnumRebindsNamesTestCase >> fixturePath [

	^ 'tests/python/enum_rebinds_names.py'

]

{ #category : 'Grail-Fixture' }
EnumRebindsNamesTestCase >> fixtureResultsName [

	^ #'r'

]
