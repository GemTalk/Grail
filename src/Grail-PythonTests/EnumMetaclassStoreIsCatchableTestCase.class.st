"A store on enum.EnumType no longer ends the script.  Grail's EnumType is
Enum class, a Smalltalk metaclass, which does not reach the class-side
methods of Object class.  The class attribute store sent it one, so the store
was an uncatchable MessageNotUnderstood, and the messages naming the class
read 'Enum class' (#3442).  Metaclass3 now answers both.  Grail still refuses
the store itself, which CPython accepts (#3441).

The test loads tests/python/enum_metaclass_store_is_catchable.py and compares
every check with CPython's answer."
Class {
	#name : 'EnumMetaclassStoreIsCatchableTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
EnumMetaclassStoreIsCatchableTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
EnumMetaclassStoreIsCatchableTestCase >> fixtureModuleName [

	^ 'enum_metaclass_store_is_catchable'

]

{ #category : 'Grail-Fixture' }
EnumMetaclassStoreIsCatchableTestCase >> fixturePath [

	^ 'tests/python/enum_metaclass_store_is_catchable.py'

]
