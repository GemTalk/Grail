"A class-body def or class that is not a method or a nested class the class
keeps (#2402, #2430).

A def the body takes back with a later ``del'' and a def or class of a name the
body declares ``global'' or ``nonlocal'' are built where they stand and stored
where CPython stores them: in the class namespace, where the ``del'' finds
them, or in the module or the enclosing function.

The test loads tests/python/class_body_deleted_and_declared_defs.py and
compares every check with CPython's answer."
Class {
	#name : 'ClassBodyDeletedAndDeclaredDefsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassBodyDeletedAndDeclaredDefsTestCase >> fixtureCheckCount [

	^ 38

]

{ #category : 'Grail-Fixture' }
ClassBodyDeletedAndDeclaredDefsTestCase >> fixtureModuleName [

	^ 'classbodydeletedanddeclareddefs'

]

{ #category : 'Grail-Fixture' }
ClassBodyDeletedAndDeclaredDefsTestCase >> fixturePath [

	^ 'tests/python/class_body_deleted_and_declared_defs.py'

]
