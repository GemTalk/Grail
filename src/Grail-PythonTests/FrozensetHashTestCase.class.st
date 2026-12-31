"The hash of a frozenset is CPython's, and the one Set._hash computes (#3751).

The test loads tests/python/frozenset_hash.py and compares every check with
CPython's answer."
Class {
	#name : 'FrozensetHashTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FrozensetHashTestCase >> fixtureCheckCount [

	^ 26

]

{ #category : 'Grail-Fixture' }
FrozensetHashTestCase >> fixtureModuleName [

	^ 'frozenset_hash'

]

{ #category : 'Grail-Fixture' }
FrozensetHashTestCase >> fixturePath [

	^ 'tests/python/frozenset_hash.py'

]
