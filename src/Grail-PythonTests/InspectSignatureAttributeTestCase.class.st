"inspect.signature honours an explicit __signature__ as CPython does: one
that is neither None nor a Signature is a TypeError, None means not set, and
the __wrapped__ walk stops at any object that has one, whatever its value.
test_inspect's test_custom_getattr.

The test loads tests/python/inspect_signature_attribute.py and compares every
check with CPython's answer."
Class {
	#name : 'InspectSignatureAttributeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
InspectSignatureAttributeTestCase >> fixtureCheckCount [

	^ 19

]

{ #category : 'Grail-Fixture' }
InspectSignatureAttributeTestCase >> fixtureModuleName [

	^ 'inspect_signature_attribute'

]

{ #category : 'Grail-Fixture' }
InspectSignatureAttributeTestCase >> fixturePath [

	^ 'tests/python/inspect_signature_attribute.py'

]

{ #category : 'Grail-Fixture' }
InspectSignatureAttributeTestCase >> fixtureResultsName [

	^ #'r'

]
