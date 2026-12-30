"An iterator that has raised StopIteration drops its sequence, so the sequence
can be collected while the iterator lives, and the iterator stays spent whatever
happens to the sequence afterwards (#3694).

The test loads tests/python/spent_iterators.py and compares every check with
CPython's answer."
Class {
	#name : 'SpentIteratorsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SpentIteratorsTestCase >> fixtureCheckCount [

	^ 54

]

{ #category : 'Grail-Fixture' }
SpentIteratorsTestCase >> fixtureModuleName [

	^ 'spent_iterators'

]

{ #category : 'Grail-Fixture' }
SpentIteratorsTestCase >> fixturePath [

	^ 'tests/python/spent_iterators.py'

]
