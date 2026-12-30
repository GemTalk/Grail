"bytearray's methods are bytearray's own, and refuse a bytes (#3544).  Grail's
bytearray inherits most of them from the class that is Python's bytes, so
bytearray.decode named bytes as its owner, was equal to bytes.decode and
answered 'a' for b'a', where CPython's bytearray defines its own and raises
TypeError.  The rows check bytearray's methods and slot wrappers against a
bytes, a bytes subclass, a bytearray and a bytearray subclass, and the
handles' names, owners, equality, reduction and binding.

The test loads tests/python/bytearray_methods_are_its_own.py and compares
every check with CPython's answer."
Class {
	#name : 'BytearrayMethodsAreItsOwnTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BytearrayMethodsAreItsOwnTestCase >> fixtureCheckCount [

	^ 16

]

{ #category : 'Grail-Fixture' }
BytearrayMethodsAreItsOwnTestCase >> fixtureModuleName [

	^ 'bytearray_methods_are_its_own'

]

{ #category : 'Grail-Fixture' }
BytearrayMethodsAreItsOwnTestCase >> fixturePath [

	^ 'tests/python/bytearray_methods_are_its_own.py'

]

{ #category : 'Grail-Fixture' }
BytearrayMethodsAreItsOwnTestCase >> fixtureResultsName [

	^ #'r'

]
