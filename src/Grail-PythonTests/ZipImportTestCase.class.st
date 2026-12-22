"Modules import from a zip file on sys.path, through sys.path_hooks.

zipimport is CPython 3.14.8's, sys.path_hooks starts with zipimporter
(sys >> path_hooks seeds it at the first read), and the import system offers
each path entry it cannot search as a directory to the hooks, caching the
finder in sys.path_importer_cache (importlib class >> ___findViaPathHooks___:,
___pathEntryFinderFor___:cache:sys:).  importlib.util.find_spec and
pkgutil.get_importer consult the hooks too.  Grail compiles source, so a zip
holding only bytecode is not importable.

The test loads tests/python/zip_import.py and compares every check with
CPython's answer."
Class {
	#name : 'ZipImportTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ZipImportTestCase >> fixtureCheckCount [

	^ 27

]

{ #category : 'Grail-Fixture' }
ZipImportTestCase >> fixtureModuleName [

	^ 'zip_import'

]

{ #category : 'Grail-Fixture' }
ZipImportTestCase >> fixturePath [

	^ 'tests/python/zip_import.py'

]
