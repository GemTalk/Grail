"gc.collect() frees a class made at run time once nothing refers to it, and
leaves whole every class something still does: its MRO, its __subclasses__ and
their order, a __del__ that needs it, a weakref callback (#3308,
ClassRecordEphemeron).

The test loads tests/python/classes_are_collected.py and compares every check
with CPython's answer."
Class {
	#name : 'ClassesAreCollectedTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassesAreCollectedTestCase >> fixtureCheckCount [

	^ 28

]

{ #category : 'Grail-Fixture' }
ClassesAreCollectedTestCase >> fixtureModuleName [

	^ 'classes_are_collected'

]

{ #category : 'Grail-Fixture' }
ClassesAreCollectedTestCase >> fixturePath [

	^ 'tests/python/classes_are_collected.py'

]
