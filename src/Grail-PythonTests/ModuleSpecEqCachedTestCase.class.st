"importlib.machinery.ModuleSpec compares by its fields with any object that
has them, is unhashable, and computes ``cached'' as CPython's property does,
with ``has_location'' and ``_set_fileattr'' one flag.

The test loads tests/python/modulespec_eq_cached.py and compares every check
with CPython's answer."
Class {
	#name : 'ModuleSpecEqCachedTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleSpecEqCachedTestCase >> fixtureCheckCount [

	^ 23

]

{ #category : 'Grail-Fixture' }
ModuleSpecEqCachedTestCase >> fixtureModuleName [

	^ 'modulespec_eq_cached'

]

{ #category : 'Grail-Fixture' }
ModuleSpecEqCachedTestCase >> fixturePath [

	^ 'tests/python/modulespec_eq_cached.py'

]
