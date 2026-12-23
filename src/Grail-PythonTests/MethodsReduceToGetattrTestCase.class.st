"A method reduces to ``(getattr, (owner, name))'', as CPython's does, so
copy and pickle rebuild it by reading it again.  A method descriptor, a slot
wrapper, a method-wrapper, a bound builtin and a bound method all answered
NotImplemented, and copy.copy then built a blank instance of the reported
type: ``copy.copy(str.upper)'' was a method_descriptor that could not be
called (#3093).

The test loads tests/python/methods_reduce_to_getattr.py and compares every
check with CPython's answer."
Class {
	#name : 'MethodsReduceToGetattrTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MethodsReduceToGetattrTestCase >> fixtureCheckCount [

	^ 412

]

{ #category : 'Grail-Fixture' }
MethodsReduceToGetattrTestCase >> fixtureModuleName [

	^ 'methods_reduce_to_getattr'

]

{ #category : 'Grail-Fixture' }
MethodsReduceToGetattrTestCase >> fixturePath [

	^ 'tests/python/methods_reduce_to_getattr.py'

]
