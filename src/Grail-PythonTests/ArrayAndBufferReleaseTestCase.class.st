"array.array answers as CPython's does -- conversions and their messages,
slices, comparison, pickling, the iterator, _array_reconstructor -- and keeps
CPython's export rules: it refuses to resize while a view of it is held, and
a view of an 'f' or 'd' array has the array's format, so it reads, writes,
compares and casts as floats.

And every buffer consumer releases what it takes (#2815): bytes(x),
bytearray(x), b''.join, a bytes search, BytesIO.write and readinto, FileIO
and os readinto, struct's pack_into and unpack_from, int(x), float(x),
int.from_bytes and str(x, encoding) each call a Python exporter's
__release_buffer__ once, as CPython's do, and pack_into packs a cast view
byte for byte.

The test loads tests/python/array_and_buffer_release.py and compares every
check with CPython's answer."
Class {
	#name : 'ArrayAndBufferReleaseTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ArrayAndBufferReleaseTestCase >> fixtureCheckCount [

	^ 132

]

{ #category : 'Grail-Fixture' }
ArrayAndBufferReleaseTestCase >> fixtureModuleName [

	^ 'array_and_buffer_release'

]

{ #category : 'Grail-Fixture' }
ArrayAndBufferReleaseTestCase >> fixturePath [

	^ 'tests/python/array_and_buffer_release.py'

]

{ #category : 'Grail-Fixture' }
ArrayAndBufferReleaseTestCase >> fixtureResultsName [

	^ #'r'

]
