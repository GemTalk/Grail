"importlib.util.find_spec for a module that is out of sys.modules, and what
is built on it: module_from_spec and LazyLoader.  A module implemented in
Smalltalk has no source file, and find_spec answered None for math and a
namespace package for html (#3500).

The test loads tests/python/find_spec_unloaded_module.py and compares every
check with CPython's answer."
Class {
	#name : 'FindSpecUnloadedModuleTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FindSpecUnloadedModuleTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
FindSpecUnloadedModuleTestCase >> fixtureModuleName [

	^ 'find_spec_unloaded_module'

]

{ #category : 'Grail-Fixture' }
FindSpecUnloadedModuleTestCase >> fixturePath [

	^ 'tests/python/find_spec_unloaded_module.py'

]
