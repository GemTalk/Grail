"One base's value against another's method: the first class of the MRO decides.

A class statement with several bases copies what its other bases hold onto the
class, methods in one pass and values in another, and neither asked about the
other.  ``class R(P, Q)'' with its own ``def m'' answered Q's ``m = 'x'''
(importlib ___mergeSecondaryBases___:bases:resolved:).

The test loads tests/python/value_or_def_by_mro.py and compares every check with
CPython's answer."
Class {
	#name : 'ValueOrDefByMroTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ValueOrDefByMroTestCase >> fixtureCheckCount [

	^ 29

]

{ #category : 'Grail-Fixture' }
ValueOrDefByMroTestCase >> fixtureModuleName [

	^ 'valueordefbymro'

]

{ #category : 'Grail-Fixture' }
ValueOrDefByMroTestCase >> fixturePath [

	^ 'tests/python/value_or_def_by_mro.py'

]
