"
A class attribute assigned or deleted at run time, a method included, is what every
class with that class in its MRO uses: also one that names it as a second base, when
the class had only inherited what is replaced, and after an assignment to __bases__.

The test loads tests/python/patched_bases.py and compares every check with CPython's
answer.
"
Class {
	#name : 'PatchedBasesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PatchedBasesTestCase >> fixtureCheckCount [

	^ 6

]

{ #category : 'Grail-Fixture' }
PatchedBasesTestCase >> fixtureModuleName [

	^ 'patched_bases'

]

{ #category : 'Grail-Fixture' }
PatchedBasesTestCase >> fixturePath [

	^ 'tests/python/patched_bases.py'

]
