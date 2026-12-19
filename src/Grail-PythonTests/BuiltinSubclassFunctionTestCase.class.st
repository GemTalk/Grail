"A function assigned in a subclass of a built-in is a method, as in any class.

``class C(dict): f = function'' called function without the instance (object >>
___pyAttrLoad___:).

The test loads tests/python/builtin_subclass_function.py and compares every check with
CPython's answer."
Class {
	#name : 'BuiltinSubclassFunctionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinSubclassFunctionTestCase >> fixtureCheckCount [

	^ 97

]

{ #category : 'Grail-Fixture' }
BuiltinSubclassFunctionTestCase >> fixtureModuleName [

	^ 'builtinsubclassfunction'

]

{ #category : 'Grail-Fixture' }
BuiltinSubclassFunctionTestCase >> fixturePath [

	^ 'tests/python/builtin_subclass_function.py'

]
