"Ordering two lists or tuples finds the first pair of elements that are not
equal by Python equality -- identity, then the element's __eq__ -- as CPython's
list_richcompare and tuple_richcompare do, and compares only that pair with
the operator.  A Smalltalk = found it before (#3397).

The test loads tests/python/sequence_ordering_rich_eq.py and compares every
check with CPython's answer."
Class {
	#name : 'SequenceOrderingRichEqTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SequenceOrderingRichEqTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
SequenceOrderingRichEqTestCase >> fixtureModuleName [

	^ 'sequence_ordering_rich_eq'

]

{ #category : 'Grail-Fixture' }
SequenceOrderingRichEqTestCase >> fixturePath [

	^ 'tests/python/sequence_ordering_rich_eq.py'

]

{ #category : 'Grail-Fixture' }
SequenceOrderingRichEqTestCase >> fixtureResultsName [

	^ #'r'

]
