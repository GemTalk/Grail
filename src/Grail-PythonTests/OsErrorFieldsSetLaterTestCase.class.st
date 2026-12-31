"What str() of an OSError shows when its fields are set or deleted later."
Class {
	#name : 'OsErrorFieldsSetLaterTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsErrorFieldsSetLaterTestCase >> fixtureCheckCount [

	^ 21

]

{ #category : 'Grail-Fixture' }
OsErrorFieldsSetLaterTestCase >> fixtureModuleName [

	^ 'oserror_fields_set_later'

]

{ #category : 'Grail-Fixture' }
OsErrorFieldsSetLaterTestCase >> fixturePath [

	^ 'tests/python/oserror_fields_set_later.py'

]

{ #category : 'Grail-Fixture' }
OsErrorFieldsSetLaterTestCase >> fixtureResultsName [

	^ #'r'

]
