"A .pyc in a zip archive imports, as CPython's does: a Grail .pyc loads,
bytecode is tried before the source beside it and kept only while its
timestamp and size, or its hash, still match, and a bad one alone names the
reason.  zipimport used to refuse every .pyc.

The test loads tests/python/zipimport_pyc.py and compares every check with
CPython's answer."
Class {
	#name : 'ZipimportPycTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ZipimportPycTestCase >> fixtureCheckCount [

	^ 8

]

{ #category : 'Grail-Fixture' }
ZipimportPycTestCase >> fixtureModuleName [

	^ 'zipimport_pyc'

]

{ #category : 'Grail-Fixture' }
ZipimportPycTestCase >> fixturePath [

	^ 'tests/python/zipimport_pyc.py'

]
