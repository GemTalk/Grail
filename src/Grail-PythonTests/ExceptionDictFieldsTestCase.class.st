"
The built-in fields of an exception are attributes and no entries of its __dict__: vars(OSError(1, 'x')) is empty (#4180).
"
Class {
	#name : 'ExceptionDictFieldsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExceptionDictFieldsTestCase >> fixtureCheckCount [

	^ 48

]

{ #category : 'Grail-Fixture' }
ExceptionDictFieldsTestCase >> fixtureModuleName [

	^ 'exception_dict_fields'

]

{ #category : 'Grail-Fixture' }
ExceptionDictFieldsTestCase >> fixturePath [

	^ 'tests/python/exception_dict_fields.py'

]

{ #category : 'Grail-Fixture' }
ExceptionDictFieldsTestCase >> fixtureResultsName [

	^ #'r'

]
