"importlib.machinery.FileFinder, and a source loader's get_code.

FileFinder is CPython's path entry finder for a directory: PathFinder makes
one for each directory it searches and caches it in sys.path_importer_cache,
and pkgutil reports it as a ModuleInfo's module_finder.  Grail had no such
name.  PySourceFileLoader, the loader on every module Grail imports from a
file, and importlib.machinery.SourceFileLoader had no get_code, which runpy
runs a module by.

The test loads tests/python/file_finder_and_get_code.py and compares every
check with CPython's answer."
Class {
	#name : 'FileFinderAndGetCodeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FileFinderAndGetCodeTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
FileFinderAndGetCodeTestCase >> fixtureModuleName [

	^ 'file_finder_and_get_code'

]

{ #category : 'Grail-Fixture' }
FileFinderAndGetCodeTestCase >> fixturePath [

	^ 'tests/python/file_finder_and_get_code.py'

]
