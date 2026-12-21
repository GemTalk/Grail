"__import__ takes any iterable as a fromlist (#2844), refuses a module name of
more than 1024 characters with a catchable error instead of making it a
Symbol (#2845), looks the whole name up in sys.modules before importing its
parents, and answers CPython's module for a relative import with no
fromlist.

The test loads tests/python/import_fromlist_iterator_and_long_names.py and compares every check
with CPython's answer."
Class {
	#name : 'ImportFromlistIteratorAndLongNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ImportFromlistIteratorAndLongNamesTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
ImportFromlistIteratorAndLongNamesTestCase >> fixtureModuleName [

	^ 'import_fromlist_iterator_and_long_names'

]

{ #category : 'Grail-Fixture' }
ImportFromlistIteratorAndLongNamesTestCase >> fixturePath [

	^ 'tests/python/import_fromlist_iterator_and_long_names.py'

]
