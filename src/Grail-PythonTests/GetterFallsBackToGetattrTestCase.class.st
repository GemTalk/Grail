"
An AttributeError raised by a property's getter, or by any other __get__, hands the
read to __getattr__, and to the metaclass's for a read off a class (#2623).

The test loads tests/python/getter_falls_back_to_getattr.py and compares every check
with CPython's answer.
"
Class {
	#name : 'GetterFallsBackToGetattrTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GetterFallsBackToGetattrTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
GetterFallsBackToGetattrTestCase >> fixtureModuleName [

	^ 'getter_falls_back_to_getattr'

]

{ #category : 'Grail-Fixture' }
GetterFallsBackToGetattrTestCase >> fixturePath [

	^ 'tests/python/getter_falls_back_to_getattr.py'

]
