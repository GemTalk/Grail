"A bound method's own __get__, as in CPython (#3160): it answers the method
unchanged, so a method made by ``C.m.__get__(c)'' does not bind again, and
dir() lists it.  A binding of a built-in type's method still has none
(#3105), and storing either kind on a class or in an enum body behaves as
CPython's does.

The test loads tests/python/bound_method_get.py and compares every check
with CPython's answer."
Class {
	#name : 'BoundMethodGetTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BoundMethodGetTestCase >> fixtureCheckCount [

	^ 42

]

{ #category : 'Grail-Fixture' }
BoundMethodGetTestCase >> fixtureModuleName [

	^ 'bound_method_get'

]

{ #category : 'Grail-Fixture' }
BoundMethodGetTestCase >> fixturePath [

	^ 'tests/python/bound_method_get.py'

]
