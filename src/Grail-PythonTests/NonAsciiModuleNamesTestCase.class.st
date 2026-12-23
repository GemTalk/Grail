"A module or package whose name is not ASCII imports.

Grail checks that a module file's name matches the import in case by
listing its directory, and the listing came back as raw UTF-8 bytes, which
match no name that is not ASCII: import café raised ModuleNotFoundError
while importlib.util.find_spec found café.py, and a package pkgé imported
as an empty namespace package (#2784).

The test loads tests/python/non_ascii_module_names.py and compares every
check with CPython's answer."
Class {
	#name : 'NonAsciiModuleNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NonAsciiModuleNamesTestCase >> fixtureCheckCount [

	^ 8

]

{ #category : 'Grail-Fixture' }
NonAsciiModuleNamesTestCase >> fixtureModuleName [

	^ 'non_ascii_module_names'

]

{ #category : 'Grail-Fixture' }
NonAsciiModuleNamesTestCase >> fixturePath [

	^ 'tests/python/non_ascii_module_names.py'

]
