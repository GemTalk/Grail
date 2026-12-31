"namedtuple, Counter, ChainMap, UserDict, UserList and UserString are
CPython's.

The test loads tests/python/collections_is_cpythons.py and compares every check with
CPython's answer."
Class {
	#name : 'CollectionsIsCPythonsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CollectionsIsCPythonsTestCase >> fixtureCheckCount [

	^ 36

]

{ #category : 'Grail-Fixture' }
CollectionsIsCPythonsTestCase >> fixtureModuleName [

	^ 'collections_is_cpythons'

]

{ #category : 'Grail-Fixture' }
CollectionsIsCPythonsTestCase >> fixturePath [

	^ 'tests/python/collections_is_cpythons.py'

]
