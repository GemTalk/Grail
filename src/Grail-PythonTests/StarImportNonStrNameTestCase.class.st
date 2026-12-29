"from m import * with a name that is not a str raises CPython's TypeError
(#3509): Item in m.__all__ must be str, not bytes, or, with no __all__,
Key in m.__dict__ must be str, not bytes.  The names before the bad one
stay bound.  Grail raised AttributeError naming the name's printString from
exec, and a module-level star import skipped the name silently.

The test loads tests/python/star_import_non_str_name.py and compares every
check with CPython's answer: a bytes item in __all__ and a bytes namespace
key, each under exec and in a module body, the names bound before a bad
item, a str subclass item, an ordinary star import, a module whose
__name__ is not a str, and an __all__ beside a bytes namespace key."
Class {
	#name : 'StarImportNonStrNameTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StarImportNonStrNameTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
StarImportNonStrNameTestCase >> fixtureModuleName [

	^ 'star_import_non_str_name'

]

{ #category : 'Grail-Fixture' }
StarImportNonStrNameTestCase >> fixturePath [

	^ 'tests/python/star_import_non_str_name.py'

]
