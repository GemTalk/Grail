"An instance of an int, float or str subclass keeps its number or text apart
from a Python attribute named value (#3943).

The test loads tests/python/value_on_builtin_subclasses.py and compares every
check with CPython's answer."
Class {
	#name : 'ValueOnBuiltinSubclassesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ValueOnBuiltinSubclassesTestCase >> fixtureCheckCount [

	^ 44

]

{ #category : 'Grail-Fixture' }
ValueOnBuiltinSubclassesTestCase >> fixtureModuleName [

	^ 'value_on_builtin_subclasses'

]

{ #category : 'Grail-Fixture' }
ValueOnBuiltinSubclassesTestCase >> fixturePath [

	^ 'tests/python/value_on_builtin_subclasses.py'

]

{ #category : 'Grail-Fixture' }
ValueOnBuiltinSubclassesTestCase >> fixtureResultsName [

	^ 'r'

]
