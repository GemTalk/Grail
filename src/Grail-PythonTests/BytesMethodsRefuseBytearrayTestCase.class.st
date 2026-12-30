"A method of bytes, called through the type, refuses a bytearray (#3490).
Grail's bytearray is a Smalltalk subclass of the class that is Python's
bytes, so bytes.decode(bytearray(b'a')) took the bytearray as one of bytes'
own and answered 'a', where CPython's descriptor raises TypeError.  The rows
check bytes' methods and slot wrappers against a bytearray, a bytearray
subclass, a bytes subclass and a bytes, and bytearray's own methods against
a bytearray.

The test loads tests/python/bytes_methods_refuse_bytearray.py and compares
every check with CPython's answer."
Class {
	#name : 'BytesMethodsRefuseBytearrayTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BytesMethodsRefuseBytearrayTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
BytesMethodsRefuseBytearrayTestCase >> fixtureModuleName [

	^ 'bytes_methods_refuse_bytearray'

]

{ #category : 'Grail-Fixture' }
BytesMethodsRefuseBytearrayTestCase >> fixturePath [

	^ 'tests/python/bytes_methods_refuse_bytearray.py'

]

{ #category : 'Grail-Fixture' }
BytesMethodsRefuseBytearrayTestCase >> fixtureResultsName [

	^ #'r'

]
