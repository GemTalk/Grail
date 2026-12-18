"A def replaces a value the class body gave the name earlier.

``m = None'' and then ``def m(self)'' leaves the class with the method alone.
Grail compiles the def before the body runs and stored the value after it, where
every read looks first, so the def was lost and nothing said so.  The body drops
the value when it reaches the def (ClassDefAst >> ___defsTakingABoundName___,
Object class >> ___classBodyDefTakesName___:).

The test loads tests/python/value_then_def.py and compares every check with
CPython's answer."
Class {
	#name : 'ValueThenDefTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ValueThenDefTestCase >> fixtureCheckCount [

	^ 7588

]

{ #category : 'Grail-Fixture' }
ValueThenDefTestCase >> fixtureModuleName [

	^ 'valuethendef'

]

{ #category : 'Grail-Fixture' }
ValueThenDefTestCase >> fixturePath [

	^ 'tests/python/value_then_def.py'

]
