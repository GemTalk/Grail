"Each built-in iterator answers CPython's reduction, so copy.copy and
copy.deepcopy of one give an iterator with the same items left, and those with
an index have __setstate__ (#3702).

The test loads tests/python/iterators_reduce.py and compares every check with
CPython's answer."
Class {
	#name : 'IteratorsReduceTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
IteratorsReduceTestCase >> fixtureCheckCount [

	^ 94

]

{ #category : 'Grail-Fixture' }
IteratorsReduceTestCase >> fixtureModuleName [

	^ 'iterators_reduce'

]

{ #category : 'Grail-Fixture' }
IteratorsReduceTestCase >> fixturePath [

	^ 'tests/python/iterators_reduce.py'

]
