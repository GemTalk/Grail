"memoryview reads and writes items in every native single-character format,
as CPython's does (#2816): 'f', 'd', 'e', '?', 'n', 'N' and 'P' as well as
the integer formats, 'c' as a bytes of length 1, and an item of any width
assigned through the view.  Grail knew only the integer formats, read 'c'
as an int, and refused item assignment wider than a byte.  The checks
include CPython's refusals: cast() only to a native format and never
between two non-byte formats, an assigned item of the wrong type or out of
range, a slice assigned from a buffer of another format, and hashing a view
that is not a byte format.

The test loads tests/python/memoryview_item_formats.py and compares every
check with CPython's answer."
Class {
	#name : 'MemoryviewItemFormatsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MemoryviewItemFormatsTestCase >> fixtureCheckCount [

	^ 137

]

{ #category : 'Grail-Fixture' }
MemoryviewItemFormatsTestCase >> fixtureModuleName [

	^ 'memoryview_item_formats'

]

{ #category : 'Grail-Fixture' }
MemoryviewItemFormatsTestCase >> fixturePath [

	^ 'tests/python/memoryview_item_formats.py'

]

{ #category : 'Grail-Fixture' }
MemoryviewItemFormatsTestCase >> fixtureResultsName [

	^ #'r'

]
