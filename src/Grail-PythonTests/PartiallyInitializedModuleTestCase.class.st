"The errors of an import cycle say the module is partially initialized, as
CPython's module_getattro and IMPORT_FROM do while its import is running
(#3506).  Grail said only that the name was missing (test_import's
test_circular_import, test_circular_from_import and test_crossreference2).

The test loads tests/python/partially_initialized_module.py and compares every
check with CPython's answer: a module reading itself, from-imports in a cycle
and the ImportError's attributes, a relative cycle, a package and its submodule
both loading or only the submodule, the wording once the import is over,
getattr and hasattr, a def not reached yet, a module __getattr__, a module with
no __spec__, and loaders whose spec names no file."
Class {
	#name : 'PartiallyInitializedModuleTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PartiallyInitializedModuleTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
PartiallyInitializedModuleTestCase >> fixtureModuleName [

	^ 'partially_initialized_module'

]

{ #category : 'Grail-Fixture' }
PartiallyInitializedModuleTestCase >> fixturePath [

	^ 'tests/python/partially_initialized_module.py'

]
