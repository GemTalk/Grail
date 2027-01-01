"object.__new__ refuses a type whose own __new__ builds the instance (#3844)."
Class {
	#name : 'ObjectNewRefusesBuiltinTypesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ObjectNewRefusesBuiltinTypesTestCase >> fixtureCheckCount [

	^ 304

]

{ #category : 'Grail-Fixture' }
ObjectNewRefusesBuiltinTypesTestCase >> fixtureModuleName [

	^ 'object_new_refuses_builtin_types'

]

{ #category : 'Grail-Fixture' }
ObjectNewRefusesBuiltinTypesTestCase >> fixturePath [

	^ 'tests/python/object_new_refuses_builtin_types.py'

]

{ #category : 'Grail-Fixture' }
ObjectNewRefusesBuiltinTypesTestCase >> fixtureResultsName [

	^ #'r'

]
