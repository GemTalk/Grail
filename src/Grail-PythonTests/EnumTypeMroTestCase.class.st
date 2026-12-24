"enum.EnumType's __bases__, __base__ and __mro__ name type, as CPython's
do: (type,) and (EnumType, type, object).  Grail writes EnumType in
Smalltalk, as Enum class, and reported that metaclass's GemStone ancestry,
PythonInstance class up to Behavior, so inspect.getmro(type(Color)) and pydoc
met classes that are not Python objects (#3179).  EnumType.__subclasses__(),
which pydoc asks of every class it documents, was an uncatchable
MessageNotUnderstood.

The test loads tests/python/enumtype_mro.py and compares every check with
CPython's answer."
Class {
	#name : 'EnumTypeMroTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
EnumTypeMroTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
EnumTypeMroTestCase >> fixtureModuleName [

	^ 'enumtype_mro'

]

{ #category : 'Grail-Fixture' }
EnumTypeMroTestCase >> fixturePath [

	^ 'tests/python/enumtype_mro.py'

]
