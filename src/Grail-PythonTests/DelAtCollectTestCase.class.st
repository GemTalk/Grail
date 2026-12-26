"A Python class's __del__ runs once the collector finds its instance dead:
at gc.collect(), or the next safe point after it.  Grail never called it at
all (#2755).  Defining a class with a __new__ no longer makes a throwaway
instance of it either.

The test loads tests/python/del_at_collect.py and compares every check
with CPython's answer."
Class {
	#name : 'DelAtCollectTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DelAtCollectTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
DelAtCollectTestCase >> fixtureModuleName [

	^ 'del_at_collect'

]

{ #category : 'Grail-Fixture' }
DelAtCollectTestCase >> fixturePath [

	^ 'tests/python/del_at_collect.py'

]
