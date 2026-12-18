"An override hides its base's method whatever number of arguments either takes.

Grail spells a method's argument count in its selector, so ``def m(self)'' over
``def m(self, a)'' left ``m:'' to the base, and Sub().m(1) ran the base's method
where CPython raises TypeError (Behavior >>
___grailCoverInheritedSpellings___).

The test loads tests/python/narrower_override.py and compares every check with
CPython's answer."
Class {
	#name : 'NarrowerOverrideTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NarrowerOverrideTestCase >> fixtureCheckCount [

	^ 49

]

{ #category : 'Grail-Fixture' }
NarrowerOverrideTestCase >> fixtureModuleName [

	^ 'narroweroverride'

]

{ #category : 'Grail-Fixture' }
NarrowerOverrideTestCase >> fixturePath [

	^ 'tests/python/narrower_override.py'

]
