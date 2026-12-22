"A bytearray slice store or delete moves only what it must (#2954).

A step-1 slice store copied the whole bytearray, prefix, new bytes and
suffix, through an OrderedCollection and back, so a one-byte store into a
1 MB bytearray took 85 ms, and ``del b[:n]'' the same.  Now the new bytes
go in with one primitive copy and the suffix moves once, when the length
changes.  The fixture checks every answer against CPython's (stores that
grow, shrink and keep the length, from every kind of value, into itself,
extended slices, refusals, a live export, a value that resizes the
bytearray while it is read) and that one-byte stores and deletes on 1 MB
cost about what they do on 1 KB.

The test loads tests/python/bytearray_slice_stores.py and compares every
check with CPython's answer."
Class {
	#name : 'BytearraySliceStoresTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BytearraySliceStoresTestCase >> fixtureCheckCount [

	^ 26

]

{ #category : 'Grail-Fixture' }
BytearraySliceStoresTestCase >> fixtureModuleName [

	^ 'bytearray_slice_stores'

]

{ #category : 'Grail-Fixture' }
BytearraySliceStoresTestCase >> fixturePath [

	^ 'tests/python/bytearray_slice_stores.py'

]

{ #category : 'Grail-Fixture' }
BytearraySliceStoresTestCase >> fixtureResultsName [

	^ #'r'

]
