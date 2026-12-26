"List and tuple == compare their elements with Python's == (#3291): a str is
not equal to a bytes of the same contents, nor to a canonically equivalent
str, and an element's own __eq__ runs.  A same-class pair used to be decided
by Smalltalk's structural =, which answered True for all of these.  Also,
tuple.index names the tuple in its miss.

The test loads tests/python/sequence_equality_elements.py and compares every
check with CPython's answer."
Class {
	#name : 'SequenceEqualityElementsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SequenceEqualityElementsTestCase >> fixtureCheckCount [

	^ 72

]

{ #category : 'Grail-Fixture' }
SequenceEqualityElementsTestCase >> fixtureModuleName [

	^ 'sequence_equality_elements'

]

{ #category : 'Grail-Fixture' }
SequenceEqualityElementsTestCase >> fixturePath [

	^ 'tests/python/sequence_equality_elements.py'

]
