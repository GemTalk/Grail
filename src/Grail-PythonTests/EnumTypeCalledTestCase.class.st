"enum.EnumType called with a name, bases and a namespace, and the names an enum makes members of (#2986).

The test loads tests/python/enum_type_called.py and compares every check with CPython's
answer."
Class {
	#name : 'EnumTypeCalledTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
EnumTypeCalledTestCase >> fixtureCheckCount [

	^ 27

]

{ #category : 'Grail-Fixture' }
EnumTypeCalledTestCase >> fixtureModuleName [

	^ 'enum_type_called'

]

{ #category : 'Grail-Fixture' }
EnumTypeCalledTestCase >> fixturePath [

	^ 'tests/python/enum_type_called.py'

]

{ #category : 'Grail-Fixture' }
EnumTypeCalledTestCase >> fixtureResultsName [

	^ #'r'

]
