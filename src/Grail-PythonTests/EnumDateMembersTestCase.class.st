"The members of an enum of dates, times or timedeltas are those objects, with their attributes and operators (#3912)."
Class {
	#name : 'EnumDateMembersTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
EnumDateMembersTestCase >> fixtureCheckCount [

	^ 26

]

{ #category : 'Grail-Fixture' }
EnumDateMembersTestCase >> fixtureModuleName [

	^ 'enum_date_members'

]

{ #category : 'Grail-Fixture' }
EnumDateMembersTestCase >> fixturePath [

	^ 'tests/python/enum_date_members.py'

]

{ #category : 'Grail-Fixture' }
EnumDateMembersTestCase >> fixtureResultsName [

	^ 'r'

]
