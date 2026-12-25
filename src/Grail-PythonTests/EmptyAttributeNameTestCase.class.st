"An attribute named '' is legal, as in CPython (#2763): setattr stores it,
getattr reads it back and __dict__ lists it, on an instance, a module, a
function and a class; before one is stored, ``'' in obj.__dict__'' is False and
the reads miss as for any other name.  Each of these used to stop the program
with an error no ``except'' could catch.

The test loads tests/python/empty_attribute_name.py and compares every check
with CPython's answer."
Class {
	#name : 'EmptyAttributeNameTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
EmptyAttributeNameTestCase >> fixtureCheckCount [

	^ 84

]

{ #category : 'Grail-Fixture' }
EmptyAttributeNameTestCase >> fixtureModuleName [

	^ 'empty_attribute_name'

]

{ #category : 'Grail-Fixture' }
EmptyAttributeNameTestCase >> fixturePath [

	^ 'tests/python/empty_attribute_name.py'

]
