"A class that lists a plain mixin before io.BytesIO or io.StringIO is one,
built on the io class's layout as CPython's is: CPython's test_io makes its
mock raw files this way (``class CMockFileIO(MockFileIO, io.BytesIO)'').
Grail rooted such a class at the mixin, so BytesIO's read sent ___startOver
to an object without it and ``CMockUnseekableIO(b'x')'' refused its
argument.

The test loads tests/python/memory_io_after_a_mixin.py and compares every
check with CPython's answer."
Class {
	#name : 'MemoryIoAfterAMixinTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MemoryIoAfterAMixinTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
MemoryIoAfterAMixinTestCase >> fixtureModuleName [

	^ 'memory_io_after_a_mixin'

]

{ #category : 'Grail-Fixture' }
MemoryIoAfterAMixinTestCase >> fixturePath [

	^ 'tests/python/memory_io_after_a_mixin.py'

]

{ #category : 'Grail-Fixture' }
MemoryIoAfterAMixinTestCase >> fixtureResultsName [

	^ #'r'

]
