"bytes and bytearray find, rfind, count, in, split, rsplit, partition and
replace share one search, which is linear for a long pattern (#3734).

The test loads tests/python/bytes_search_family.py and compares every check
with a reference search or with CPython's answer."
Class {
	#name : 'BytesSearchFamilyTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BytesSearchFamilyTestCase >> fixtureCheckCount [

	^ 33

]

{ #category : 'Grail-Fixture' }
BytesSearchFamilyTestCase >> fixtureModuleName [

	^ 'bytes_search_family'

]

{ #category : 'Grail-Fixture' }
BytesSearchFamilyTestCase >> fixturePath [

	^ 'tests/python/bytes_search_family.py'

]
