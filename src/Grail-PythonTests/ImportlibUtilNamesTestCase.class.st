"importlib.util's public names are CPython's: find_spec is util's own, with
CPython's signature, and util has no ModuleSpec (#3286).  That find_spec was
an import before it was a def, which a deployed module rebuilt in place used
to ignore (#3047).

The test loads tests/python/importlib_util_names.py and compares every check
with CPython's answer."
Class {
	#name : 'ImportlibUtilNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ImportlibUtilNamesTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
ImportlibUtilNamesTestCase >> fixtureModuleName [

	^ 'importlib_util_names'

]

{ #category : 'Grail-Fixture' }
ImportlibUtilNamesTestCase >> fixturePath [

	^ 'tests/python/importlib_util_names.py'

]
