"vars(), __dict__ and dir() of an instance of a Python subclass of a built-in
type, property among them (#3892), and the refusals of an instance of the type
itself.

The test loads tests/python/vars_of_a_builtin_subclass.py and compares every check with
CPython's answer."
Class {
	#name : 'VarsOfABuiltinSubclassTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
VarsOfABuiltinSubclassTestCase >> fixtureCheckCount [

	^ 158

]

{ #category : 'Grail-Fixture' }
VarsOfABuiltinSubclassTestCase >> fixtureModuleName [

	^ 'vars_of_a_builtin_subclass'

]

{ #category : 'Grail-Fixture' }
VarsOfABuiltinSubclassTestCase >> fixturePath [

	^ 'tests/python/vars_of_a_builtin_subclass.py'

]

{ #category : 'Grail-Fixture' }
VarsOfABuiltinSubclassTestCase >> fixtureResultsName [

	^ #'r'

]
