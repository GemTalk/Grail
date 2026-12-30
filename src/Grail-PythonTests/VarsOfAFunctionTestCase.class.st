"
vars() of a function or a method is its __dict__ (#3618).

builtins >> vars: listed the fields of the Smalltalk object behind it instead.

The test loads tests/python/vars_of_a_function.py and compares every check with
CPython's answer.
"
Class {
	#name : 'VarsOfAFunctionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
VarsOfAFunctionTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
VarsOfAFunctionTestCase >> fixtureModuleName [

	^ 'vars_of_a_function'

]

{ #category : 'Grail-Fixture' }
VarsOfAFunctionTestCase >> fixturePath [

	^ 'tests/python/vars_of_a_function.py'

]
