"A built-in method descriptor binds as CPython's does: a classmethod_descriptor
stored on a class binds to the class when read off it, read through an
instance or found by a call, and the built-in callable types' __get__ and
__call__, read off the type and handed an instance, bind or call it.
test_inspect's test_signature_on_callable_objects.

The test loads tests/python/builtin_descriptor_protocol.py and compares every
check with CPython's answer."
Class {
	#name : 'BuiltinDescriptorProtocolTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinDescriptorProtocolTestCase >> fixtureCheckCount [

	^ 24

]

{ #category : 'Grail-Fixture' }
BuiltinDescriptorProtocolTestCase >> fixtureModuleName [

	^ 'builtin_descriptor_protocol'

]

{ #category : 'Grail-Fixture' }
BuiltinDescriptorProtocolTestCase >> fixturePath [

	^ 'tests/python/builtin_descriptor_protocol.py'

]

{ #category : 'Grail-Fixture' }
BuiltinDescriptorProtocolTestCase >> fixtureResultsName [

	^ #'r'

]
