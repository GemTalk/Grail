"Operations on built-in types whose errors no except clause could catch: a dict
cleared by the __repr__ of a value in it (#2834), a str as a method's count or
width (#3009), a 256th attribute stored through an instance's __dict__ (#2630),
a class body that reads a name after deleting it (#2392).  Each ended the
process.

The test loads tests/python/builtin_operation_errors_are_catchable.py and
compares every check with CPython's answer."
Class {
	#name : 'BuiltinOperationErrorsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinOperationErrorsTestCase >> fixtureCheckCount [

	^ 46

]

{ #category : 'Grail-Fixture' }
BuiltinOperationErrorsTestCase >> fixtureModuleName [

	^ 'builtin_operation_errors_are_catchable'

]

{ #category : 'Grail-Fixture' }
BuiltinOperationErrorsTestCase >> fixturePath [

	^ 'tests/python/builtin_operation_errors_are_catchable.py'

]

{ #category : 'Grail-Fixture' }
BuiltinOperationErrorsTestCase >> fixtureResultsName [

	^ #r

]
