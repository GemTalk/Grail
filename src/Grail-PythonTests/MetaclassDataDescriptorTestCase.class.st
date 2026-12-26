"A data descriptor on a metaclass outranks the class's own attribute (#2636),
and a class-body def named __module__ or __qualname__ binds the name (#3252).
test_inspect's test_getfile_class_without_module needs both.

The test loads tests/python/metaclass_data_descriptor.py and compares every
check with CPython's answer."
Class {
	#name : 'MetaclassDataDescriptorTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MetaclassDataDescriptorTestCase >> fixtureCheckCount [

	^ 25

]

{ #category : 'Grail-Fixture' }
MetaclassDataDescriptorTestCase >> fixtureModuleName [

	^ 'metaclass_data_descriptor'

]

{ #category : 'Grail-Fixture' }
MetaclassDataDescriptorTestCase >> fixturePath [

	^ 'tests/python/metaclass_data_descriptor.py'

]

{ #category : 'Grail-Fixture' }
MetaclassDataDescriptorTestCase >> fixtureResultsName [

	^ #'r'

]
