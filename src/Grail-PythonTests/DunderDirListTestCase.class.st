"__dir__() called directly answers a new list, as CPython's object.__dir__,
type.__dir__ and module.__dir__ do.  It answered a Smalltalk Array, which
only dir() converted, so sorting or appending to the answer raised
AttributeError (#3293).

The test loads tests/python/dunder_dir_list.py and compares every check
with CPython's answer."
Class {
	#name : 'DunderDirListTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DunderDirListTestCase >> fixtureCheckCount [

	^ 17

]

{ #category : 'Grail-Fixture' }
DunderDirListTestCase >> fixtureModuleName [

	^ 'dunder_dir_list'

]

{ #category : 'Grail-Fixture' }
DunderDirListTestCase >> fixturePath [

	^ 'tests/python/dunder_dir_list.py'

]
