"bytes and bytearray split, splitlines, expandtabs and hex in linear time (#3006).

Each built its result a byte at a time with a concatenation, which copies
the result so far, so a 128 KB part, line or string took 0.5 to 1 s where
CPython takes well under a millisecond; replace with no match (which splits)
and memoryview.hex (which calls bytes.hex) went the same way.  Each part is
now copied once, expandtabs sizes its result and then fills it, and hex is
the kernel's primitive.  The fixture checks every answer against CPython's
(separators and maxsplit at their edges, line breaks, tab sizes including 0
and negative, result types for subclasses, which results are the receiver
itself, and 1 MB results byte for byte) and that 256 KB costs at most 64
times what 16 KB does: about 16 when linear, 256 when quadratic.

The test loads tests/python/bytes_builders_linear.py and compares every
check with CPython's answer."
Class {
	#name : 'BytesBuildersLinearTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BytesBuildersLinearTestCase >> fixtureCheckCount [

	^ 33

]

{ #category : 'Grail-Fixture' }
BytesBuildersLinearTestCase >> fixtureModuleName [

	^ 'bytes_builders_linear'

]

{ #category : 'Grail-Fixture' }
BytesBuildersLinearTestCase >> fixturePath [

	^ 'tests/python/bytes_builders_linear.py'

]

{ #category : 'Grail-Fixture' }
BytesBuildersLinearTestCase >> fixtureResultsName [

	^ #'r'

]
