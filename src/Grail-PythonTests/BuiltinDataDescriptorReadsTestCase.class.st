"A built-in type's struct members and getsets -- ``range.start'',
``OSError.errno'', ``BaseException.args'' -- read off the class as CPython's
member and getset descriptors, which set and delete through the instance's
own store.  Grail answered method descriptors, which pydoc and inspect call
methods (test_pydoc TestDescriptions).

The test loads tests/python/builtin_data_descriptor_reads.py and compares
every check with CPython's answer."
Class {
	#name : 'BuiltinDataDescriptorReadsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinDataDescriptorReadsTestCase >> fixtureCheckCount [

	^ 23

]

{ #category : 'Grail-Fixture' }
BuiltinDataDescriptorReadsTestCase >> fixtureModuleName [

	^ 'builtin_data_descriptor_reads'

]

{ #category : 'Grail-Fixture' }
BuiltinDataDescriptorReadsTestCase >> fixturePath [

	^ 'tests/python/builtin_data_descriptor_reads.py'

]
