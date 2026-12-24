"importlib.abc's loaders carry CPython's concrete defaults, as CPython 3.14
gives them: Loader.load_module runs exec_module through
_bootstrap._load_module_shim, InspectLoader has exec_module and load_module,
and SourceLoader decodes source as PEP 263 says, turns an OSError from
get_data into ImportError, answers is_package from the file name, can be
imported through, and keeps CPython's deprecated path_mtime and its stat
defaults.  Grail's Loader.load_module raised ImportError and its SourceLoader
decoded UTF-8 only (test_importlib's test_abc).

The test loads tests/python/importlib_abc_loaders.py and compares every check
with CPython's answer."
Class {
	#name : 'ImportlibAbcLoadersTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ImportlibAbcLoadersTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
ImportlibAbcLoadersTestCase >> fixtureModuleName [

	^ 'importlib_abc_loaders'

]

{ #category : 'Grail-Fixture' }
ImportlibAbcLoadersTestCase >> fixturePath [

	^ 'tests/python/importlib_abc_loaders.py'

]
