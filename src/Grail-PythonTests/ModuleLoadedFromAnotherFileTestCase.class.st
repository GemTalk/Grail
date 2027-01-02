"A module imported again under its name from another file names that file in its frames (#1674).

The test loads tests/python/module_loaded_from_another_file.py and compares every check with CPython's
answer."
Class {
	#name : 'ModuleLoadedFromAnotherFileTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleLoadedFromAnotherFileTestCase >> fixtureCheckCount [

	^ 40

]

{ #category : 'Grail-Fixture' }
ModuleLoadedFromAnotherFileTestCase >> fixtureModuleName [

	^ 'module_loaded_from_another_file'

]

{ #category : 'Grail-Fixture' }
ModuleLoadedFromAnotherFileTestCase >> fixturePath [

	^ 'tests/python/module_loaded_from_another_file.py'

]

{ #category : 'Grail-Fixture' }
ModuleLoadedFromAnotherFileTestCase >> fixtureResultsName [

	^ #'r'

]
