"
An f-string nested in an f-string's field is read with the fields of its own
(issue #4070).
"
Class {
	#name : 'NestedFstringsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NestedFstringsTestCase >> fixtureCheckCount [

	^ 96

]

{ #category : 'Grail-Fixture' }
NestedFstringsTestCase >> fixtureModuleName [

	^ 'nested_fstrings'

]

{ #category : 'Grail-Fixture' }
NestedFstringsTestCase >> fixturePath [

	^ 'tests/python/nested_fstrings.py'

]

{ #category : 'Grail-Fixture' }
NestedFstringsTestCase >> fixtureResultsName [

	^ #'r'

]
