"Descriptors of CPython's built-in types, as pydoc documents them:
memoryview's getsets, a struct sequence type's members, and the
__module__ a static type keeps from its instances.  test_pydoc's
test_getset_descriptor, test_structseq_member_descriptor and
test_help_output_pager.

The test loads tests/python/static_type_descriptors.py and compares every
check with CPython's answer."
Class {
	#name : 'StaticTypeDescriptorsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StaticTypeDescriptorsTestCase >> fixtureCheckCount [

	^ 57

]

{ #category : 'Grail-Fixture' }
StaticTypeDescriptorsTestCase >> fixtureModuleName [

	^ 'static_type_descriptors'

]

{ #category : 'Grail-Fixture' }
StaticTypeDescriptorsTestCase >> fixturePath [

	^ 'tests/python/static_type_descriptors.py'

]

{ #category : 'Grail-Fixture' }
StaticTypeDescriptorsTestCase >> fixtureResultsName [

	^ #'r'

]
