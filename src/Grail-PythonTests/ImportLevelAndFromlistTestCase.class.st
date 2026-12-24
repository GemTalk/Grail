"__import__ refuses a negative level with CPython's ValueError, halts a
fromlist entry that sys.modules blocks with None, and reads ``*'' in a
fromlist as the package's __all__, importing the submodules it names.
test.support's import_fresh_module raises when the named module cannot be
imported.

The test loads tests/python/import_level_and_fromlist.py and compares every
check with CPython's answer."
Class {
	#name : 'ImportLevelAndFromlistTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ImportLevelAndFromlistTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
ImportLevelAndFromlistTestCase >> fixtureModuleName [

	^ 'import_level_and_fromlist'

]

{ #category : 'Grail-Fixture' }
ImportLevelAndFromlistTestCase >> fixturePath [

	^ 'tests/python/import_level_and_fromlist.py'

]
