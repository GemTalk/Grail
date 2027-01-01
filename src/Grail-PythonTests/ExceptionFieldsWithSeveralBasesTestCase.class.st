"The fields of a built-in exception that is one of several bases (#3846)."
Class {
	#name : 'ExceptionFieldsWithSeveralBasesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExceptionFieldsWithSeveralBasesTestCase >> fixtureCheckCount [

	^ 317

]

{ #category : 'Grail-Fixture' }
ExceptionFieldsWithSeveralBasesTestCase >> fixtureModuleName [

	^ 'exception_fields_with_several_bases'

]

{ #category : 'Grail-Fixture' }
ExceptionFieldsWithSeveralBasesTestCase >> fixturePath [

	^ 'tests/python/exception_fields_with_several_bases.py'

]

{ #category : 'Grail-Fixture' }
ExceptionFieldsWithSeveralBasesTestCase >> fixtureResultsName [

	^ #'r'

]
