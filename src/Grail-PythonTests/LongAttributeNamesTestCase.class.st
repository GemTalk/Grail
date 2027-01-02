"getattr, hasattr and delattr answer for a name of more than 1,024 characters,
which cannot be a Symbol.  They ended the program with an error that no except
clause catches.

The test loads tests/python/long_attribute_names.py and compares every check with CPython's
answer."
Class {
	#name : 'LongAttributeNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
LongAttributeNamesTestCase >> fixtureCheckCount [

	^ 36

]

{ #category : 'Grail-Fixture' }
LongAttributeNamesTestCase >> fixtureModuleName [

	^ 'long_attribute_names'

]

{ #category : 'Grail-Fixture' }
LongAttributeNamesTestCase >> fixturePath [

	^ 'tests/python/long_attribute_names.py'

]

{ #category : 'Grail-Fixture' }
LongAttributeNamesTestCase >> fixtureResultsName [

	^ #'r'

]
