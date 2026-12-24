"importlib.util.find_spec as CPython's: a relative name is resolved against
its package, and is an ImportError with none; sys.meta_path is asked, in
order, so a finder put there answers; and two finds of one file answer equal
specs, because a file's loader compares equal to another for the same file.
A finder still cannot take a module Grail ships: the pinned
GrailBuiltinImporter is asked first, as the import system asks it.

The test loads tests/python/find_spec_semantics.py and compares every check
with CPython's answer."
Class {
	#name : 'FindSpecSemanticsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FindSpecSemanticsTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
FindSpecSemanticsTestCase >> fixtureModuleName [

	^ 'find_spec_semantics'

]

{ #category : 'Grail-Fixture' }
FindSpecSemanticsTestCase >> fixturePath [

	^ 'tests/python/find_spec_semantics.py'

]
