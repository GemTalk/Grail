"A text file open() returns has _CHUNK_SIZE, as CPython's does (#3247):
8192 by default, settable to a strictly positive integer, refused otherwise
with CPython's errors, never deleted, and refused on a detached file.  Grail's
text file had none, so CPython's test_io seeking tests stopped at
AttributeError before they began.

The test loads tests/python/text_chunk_size.py and compares every check with
CPython's answer."
Class {
	#name : 'TextChunkSizeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TextChunkSizeTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
TextChunkSizeTestCase >> fixtureModuleName [

	^ 'text_chunk_size'

]

{ #category : 'Grail-Fixture' }
TextChunkSizeTestCase >> fixturePath [

	^ 'tests/python/text_chunk_size.py'

]

{ #category : 'Grail-Fixture' }
TextChunkSizeTestCase >> fixtureResultsName [

	^ #'r'

]
