"FrozenImporter finds and loads CPython's frozen test modules, __hello__,
__phello__ and their aliases.  Grail's _imp answered None for every frozen
name, so test_importlib's frozen tests all errored; it now answers for that
family and for CPython's bootstrap names as CPython 3.14 does, compiling each
module from the source CPython froze it from, and sys._stdlib_dir names the
directory that source is in.

The test loads tests/python/frozen_test_modules.py and compares every check
with CPython's answer."
Class {
	#name : 'FrozenTestModulesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FrozenTestModulesTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
FrozenTestModulesTestCase >> fixtureModuleName [

	^ 'frozen_test_modules'

]

{ #category : 'Grail-Fixture' }
FrozenTestModulesTestCase >> fixturePath [

	^ 'tests/python/frozen_test_modules.py'

]
