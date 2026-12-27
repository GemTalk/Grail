"Slices are ordered by their (start, stop, step) tuples, as CPython's
slice_richcompare orders them: slice(1, 2) < slice(1, 3) is True and sorted()
orders a list of slices.  Grail's slice had only __eq__, so every ordering
raised TypeError.

The test loads tests/python/slice_ordering.py and compares every check with
CPython's answer."
Class {
	#name : 'SliceOrderingTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SliceOrderingTestCase >> fixtureCheckCount [

	^ 8

]

{ #category : 'Grail-Fixture' }
SliceOrderingTestCase >> fixtureModuleName [

	^ 'slice_ordering'

]

{ #category : 'Grail-Fixture' }
SliceOrderingTestCase >> fixturePath [

	^ 'tests/python/slice_ordering.py'

]

{ #category : 'Grail-Fixture' }
SliceOrderingTestCase >> fixtureResultsName [

	^ #'r'

]
