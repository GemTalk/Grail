"import x finds x.pyc, or a package's __init__.pyc, with no source beside
it, as CPython's import does: Grail's import system looked for source files
only, so a module or package of .pyc files on sys.path was not found, or was
taken for a namespace package.

The test loads tests/python/pyc_import.py and compares every check with
CPython's answer."
Class {
	#name : 'PycImportTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PycImportTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
PycImportTestCase >> fixtureModuleName [

	^ 'pyc_import'

]

{ #category : 'Grail-Fixture' }
PycImportTestCase >> fixturePath [

	^ 'tests/python/pyc_import.py'

]
