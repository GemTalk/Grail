"A patched @classmethod or @staticmethod is the one a call runs.

cls.make(x) inside another classmethod compiles to a direct send of make: to
the class, so it ran the compiled method whatever C.make had been assigned.  A
store over one now puts a dispatcher on the metaclass, as a store over an
instance method puts one on the class (Object class >>
___grailClassSideSelectorsForPythonName___:).

The test loads tests/python/patched_classmethods.py and compares every check
with CPython's answer."
Class {
	#name : 'PatchedClassmethodsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PatchedClassmethodsTestCase >> fixtureCheckCount [

	^ 55

]

{ #category : 'Grail-Fixture' }
PatchedClassmethodsTestCase >> fixtureModuleName [

	^ 'patchedclassmethods'

]

{ #category : 'Grail-Fixture' }
PatchedClassmethodsTestCase >> fixturePath [

	^ 'tests/python/patched_classmethods.py'

]
