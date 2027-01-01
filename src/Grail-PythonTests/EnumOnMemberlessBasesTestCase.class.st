"An enum with a data type and no members is a base for others, whether the
functional API or a class statement made it: its enum.property and its
_generate_next_value_ reach the enums made on it (#3922).

The test loads tests/python/enum_on_memberless_bases.py and compares every row
with CPython's answer."
Class {
	#name : 'EnumOnMemberlessBasesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
EnumOnMemberlessBasesTestCase >> fixtureCheckCount [

	^ 50

]

{ #category : 'Grail-Fixture' }
EnumOnMemberlessBasesTestCase >> fixtureModuleName [

	^ 'enum_on_memberless_bases'

]

{ #category : 'Grail-Fixture' }
EnumOnMemberlessBasesTestCase >> fixturePath [

	^ 'tests/python/enum_on_memberless_bases.py'

]

{ #category : 'Grail-Fixture' }
EnumOnMemberlessBasesTestCase >> fixtureResultsName [

	^ #r

]
