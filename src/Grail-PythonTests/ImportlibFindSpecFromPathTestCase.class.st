"importlib.__import__ is the builtin's, and importlib.util._find_spec_from_path
answers a module's own __spec__ or searches its parent's __path__ without
importing anything, as CPython's do (pyclbr reads modules by it).

The test loads tests/python/importlib_find_spec_from_path.py and compares
every check with CPython's answer."
Class {
	#name : 'ImportlibFindSpecFromPathTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ImportlibFindSpecFromPathTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
ImportlibFindSpecFromPathTestCase >> fixtureModuleName [

	^ 'importlib_find_spec_from_path'

]

{ #category : 'Grail-Fixture' }
ImportlibFindSpecFromPathTestCase >> fixturePath [

	^ 'tests/python/importlib_find_spec_from_path.py'

]
