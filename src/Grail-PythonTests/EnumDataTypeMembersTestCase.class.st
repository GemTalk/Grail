"An enum's member is an object of the enum's data type, made by its __new__ and
kept apart from _value_ (#3922), and super().__new__ in an enum with a data type
reaches the data type's (#3913).

The test loads tests/python/enum_data_type_members.py and compares every row with
CPython's answer."
Class {
	#name : 'EnumDataTypeMembersTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
EnumDataTypeMembersTestCase >> fixtureCheckCount [

	^ 45

]

{ #category : 'Grail-Fixture' }
EnumDataTypeMembersTestCase >> fixtureModuleName [

	^ 'enum_data_type_members'

]

{ #category : 'Grail-Fixture' }
EnumDataTypeMembersTestCase >> fixturePath [

	^ 'tests/python/enum_data_type_members.py'

]

{ #category : 'Grail-Fixture' }
EnumDataTypeMembersTestCase >> fixtureResultsName [

	^ 'r'

]
