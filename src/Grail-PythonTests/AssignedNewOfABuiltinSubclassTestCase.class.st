"A __new__ assigned to a direct subclass of str, bytes, bytearray, tuple or
dict runs when the class is called (#3763).

The test loads tests/python/assigned_new_of_a_builtin_subclass.py and compares
every check with CPython's answer."
Class {
	#name : 'AssignedNewOfABuiltinSubclassTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AssignedNewOfABuiltinSubclassTestCase >> fixtureCheckCount [

	^ 26

]

{ #category : 'Grail-Fixture' }
AssignedNewOfABuiltinSubclassTestCase >> fixtureModuleName [

	^ 'assigned_new_of_a_builtin_subclass'

]

{ #category : 'Grail-Fixture' }
AssignedNewOfABuiltinSubclassTestCase >> fixturePath [

	^ 'tests/python/assigned_new_of_a_builtin_subclass.py'

]
