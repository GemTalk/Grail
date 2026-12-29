"modulefinder scans a module through dis._find_imports and
dis._find_store_names, which Grail answers from the source a compile()
result keeps, as the union CPython's give over the module's code objects.

The test loads tests/python/modulefinder_imports_from_source.py and compares
every check with CPython's answer."
Class {
	#name : 'ModulefinderImportsFromSourceTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModulefinderImportsFromSourceTestCase >> fixtureCheckCount [

	^ 8

]

{ #category : 'Grail-Fixture' }
ModulefinderImportsFromSourceTestCase >> fixtureModuleName [

	^ 'modulefinder_imports_from_source'

]

{ #category : 'Grail-Fixture' }
ModulefinderImportsFromSourceTestCase >> fixturePath [

	^ 'tests/python/modulefinder_imports_from_source.py'

]
