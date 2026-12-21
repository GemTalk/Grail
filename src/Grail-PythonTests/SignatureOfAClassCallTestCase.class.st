"inspect.signature of a class, or of a callable object, is what the call
takes, found and bound as CPython's _signature_from_callable does.

A classmethod __new__ kept its second parameter, a staticmethod, partial or
partialmethod __init__ reported (), a staticmethod __call__ on an instance lost
its first parameter, and a metaclass with no __init__ reported () where CPython
raises ValueError.  Each method is now read raw and bound with its __get__
(src/python/stdlib/inspect.py, _signature_from_class and
_signature_from_call_method).

The test loads tests/python/signature_of_a_class_call.py and compares every
check with CPython's answer."
Class {
	#name : 'SignatureOfAClassCallTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SignatureOfAClassCallTestCase >> fixtureCheckCount [

	^ 86

]

{ #category : 'Grail-Fixture' }
SignatureOfAClassCallTestCase >> fixtureModuleName [

	^ 'signatureofaclasscall'

]

{ #category : 'Grail-Fixture' }
SignatureOfAClassCallTestCase >> fixturePath [

	^ 'tests/python/signature_of_a_class_call.py'

]
