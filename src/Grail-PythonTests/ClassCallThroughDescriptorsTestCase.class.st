"Calling a class finds its metaclass's __call__, and an instance's __init__,
the way CPython's slots do: read off the type, then bound by the value's
__get__.

A @classmethod or @staticmethod def __call__ on a metaclass made the call an
uncatchable doesNotUnderstand; any other __call__ that was not a plain def had
the class prepended, so a classmethod got the class instead of the metaclass
and a builtin or callable instance got an extra argument; and a
@staticmethod def __init__ never ran.  See Object >>
___grailMetaclassCallBinding___:meta:, Object >>
___grailMetaclassClassSideCall___: and Behavior >>
___grailNeedsVarargsByRead___:.

The test loads tests/python/class_call_through_descriptors.py and compares
every check with CPython's answer."
Class {
	#name : 'ClassCallThroughDescriptorsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassCallThroughDescriptorsTestCase >> fixtureCheckCount [

	^ 33

]

{ #category : 'Grail-Fixture' }
ClassCallThroughDescriptorsTestCase >> fixtureModuleName [

	^ 'classcallthroughdescriptors'

]

{ #category : 'Grail-Fixture' }
ClassCallThroughDescriptorsTestCase >> fixturePath [

	^ 'tests/python/class_call_through_descriptors.py'

]
