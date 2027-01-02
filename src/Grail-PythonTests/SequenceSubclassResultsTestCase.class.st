"
What +, *, a slice, copy() and the set operators answer for a subclass of a built-in
type is of the built-in type.

The test loads tests/python/sequence_subclass_results.py and compares every check with CPython's answer.
"
Class {
	#name : 'SequenceSubclassResultsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SequenceSubclassResultsTestCase >> fixtureCheckCount [

	^ 3

]

{ #category : 'Grail-Fixture' }
SequenceSubclassResultsTestCase >> fixtureModuleName [

	^ 'sequence_subclass_results'

]

{ #category : 'Grail-Fixture' }
SequenceSubclassResultsTestCase >> fixturePath [

	^ 'tests/python/sequence_subclass_results.py'

]
