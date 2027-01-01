"
A tuple that is the whole of an f-string's field stands where its items do (#4064)
"
Class {
	#name : 'TupleInAFieldTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TupleInAFieldTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
TupleInAFieldTestCase >> fixtureModuleName [

	^ 'tuple_in_a_field'

]

{ #category : 'Grail-Fixture' }
TupleInAFieldTestCase >> fixturePath [

	^ 'tests/python/tuple_in_a_field.py'

]

{ #category : 'Grail-Fixture' }
TupleInAFieldTestCase >> fixtureResultsName [

	^ #'r'

]
