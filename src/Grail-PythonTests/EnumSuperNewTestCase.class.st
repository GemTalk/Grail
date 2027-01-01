"super().__new__ in an enum's own __new__ calls the data type's, and is refused where Enum's comes first (#3913)."
Class {
	#name : 'EnumSuperNewTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
EnumSuperNewTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
EnumSuperNewTestCase >> fixtureModuleName [

	^ 'enum_super_new'

]

{ #category : 'Grail-Fixture' }
EnumSuperNewTestCase >> fixturePath [

	^ 'tests/python/enum_super_new.py'

]
