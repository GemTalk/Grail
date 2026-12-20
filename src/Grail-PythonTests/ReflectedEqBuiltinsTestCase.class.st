"==/!= give the other operand's __eq__/__ne__ its turn when the left one is
bytes, bytearray, set, frozenset or range, as CPython's NotImplemented does,
and a foreign operand without one still compares unequal.

The test loads tests/python/reflected_eq_builtins.py and compares every check
with CPython's answer."
Class {
	#name : 'ReflectedEqBuiltinsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ReflectedEqBuiltinsTestCase >> fixtureCheckCount [

	^ 69

]

{ #category : 'Grail-Fixture' }
ReflectedEqBuiltinsTestCase >> fixtureModuleName [

	^ 'reflected_eq_builtins'

]

{ #category : 'Grail-Fixture' }
ReflectedEqBuiltinsTestCase >> fixturePath [

	^ 'tests/python/reflected_eq_builtins.py'

]

{ #category : 'Grail-Fixture' }
ReflectedEqBuiltinsTestCase >> fixtureResultsName [

	^ #'r'

]
