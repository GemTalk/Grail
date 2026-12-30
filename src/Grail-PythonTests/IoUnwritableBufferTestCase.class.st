"What io's classes refuse over a buffer that cannot write (#2818's test_io
rows): TextIOWrapper.write, and a method of io.BufferedIOBase that another
class borrows.

The test loads tests/python/io_unwritable_buffer.py and compares every check
with CPython's answer."
Class {
	#name : 'IoUnwritableBufferTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
IoUnwritableBufferTestCase >> fixtureCheckCount [

	^ 6

]

{ #category : 'Grail-Fixture' }
IoUnwritableBufferTestCase >> fixtureModuleName [

	^ 'io_unwritable_buffer'

]

{ #category : 'Grail-Fixture' }
IoUnwritableBufferTestCase >> fixturePath [

	^ 'tests/python/io_unwritable_buffer.py'

]

{ #category : 'Grail-Fixture' }
IoUnwritableBufferTestCase >> fixtureResultsName [

	^ #'r'

]
