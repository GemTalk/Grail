"bytes and bytearray copy their bytes with one primitive copy (#2974).

About 25 methods built their result a byte at a time, about 38 ns a byte,
so copying, concatenating or joining a megabyte took ~40 ms where CPython
takes tens of microseconds.  Each now copies with one
replaceFrom:to:with:startingAt:, and the padding methods double their fill
the same way.  The fixture checks every answer against CPython's (the copy
constructors, +, join, the strips, removeprefix/removesuffix,
partition/rpartition, rsplit, the padding methods, %, translate with a
delete set, replace with an empty old, bytearray.copy, the result types for
subclasses, and 1 MB results byte for byte) and that each 1 MB operation
costs about what a 1 MB slice, one primitive copy, does.

The test loads tests/python/bytes_copies.py and compares every check with
CPython's answer."
Class {
	#name : 'BytesCopiesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BytesCopiesTestCase >> fixtureCheckCount [

	^ 36

]

{ #category : 'Grail-Fixture' }
BytesCopiesTestCase >> fixtureModuleName [

	^ 'bytes_copies'

]

{ #category : 'Grail-Fixture' }
BytesCopiesTestCase >> fixturePath [

	^ 'tests/python/bytes_copies.py'

]

{ #category : 'Grail-Fixture' }
BytesCopiesTestCase >> fixtureResultsName [

	^ #'r'

]
