"isinstance(x, types.MethodType) is decided by type(x), then x.__class__, as
CPython decides it -- not by whether x answers __func__ and __self__.  An
object whose __getattr__ answers every name (mock's sentinel, a Mock, a
proxy) counted as a method, and mock then asked inspect.signature about the
object itself instead of its __call__ (_types._MethodTypeMeta).

The test loads tests/python/method_type_isinstance.py and compares every
check with CPython's answer."
Class {
	#name : 'MethodTypeIsinstanceTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MethodTypeIsinstanceTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
MethodTypeIsinstanceTestCase >> fixtureModuleName [

	^ 'method_type_isinstance'

]

{ #category : 'Grail-Fixture' }
MethodTypeIsinstanceTestCase >> fixturePath [

	^ 'tests/python/method_type_isinstance.py'

]
