"gc is a built-in module, as CPython's is: BuiltinImporter finds it, it is
in sys.builtin_module_names, and modulefinder stops at it instead of scanning
gc.py and finding the weakref its collect() imported.

The test loads tests/python/gc_is_a_builtin_module.py and compares every
check with CPython's answer."
Class {
	#name : 'GcIsABuiltinModuleTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GcIsABuiltinModuleTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
GcIsABuiltinModuleTestCase >> fixtureModuleName [

	^ 'gc_is_a_builtin_module'

]

{ #category : 'Grail-Fixture' }
GcIsABuiltinModuleTestCase >> fixturePath [

	^ 'tests/python/gc_is_a_builtin_module.py'

]
