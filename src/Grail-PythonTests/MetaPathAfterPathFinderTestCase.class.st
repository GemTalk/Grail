"A finder appended to sys.meta_path is asked after the sys.path search (#3091).

CPython's sys.meta_path ends with PathFinder, so an appended finder is asked
only for a name the sys.path search missed, and insert(0, f) is how a finder
asks to go first.  Grail asked every finder before its native search, so an
appended finder could take over a module on sys.path: test_doctest's
TestHook appends one that answers every name, and test_lineendings failed.
sys.meta_path is now given importlib.machinery.PathFinder at its first
read, and the finders after it are asked once the native search has missed.

The test loads tests/python/meta_path_after_path_finder.py and compares
every check with CPython's answer."
Class {
	#name : 'MetaPathAfterPathFinderTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MetaPathAfterPathFinderTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
MetaPathAfterPathFinderTestCase >> fixtureModuleName [

	^ 'meta_path_after_path_finder'

]

{ #category : 'Grail-Fixture' }
MetaPathAfterPathFinderTestCase >> fixturePath [

	^ 'tests/python/meta_path_after_path_finder.py'

]
