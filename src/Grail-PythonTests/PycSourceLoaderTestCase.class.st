"A .pyc is written, as CPython writes one: py_compile compiles a source file
to its __pycache__ .pyc, SourceFileLoader's get_code reads that .pyc while it
is current and writes one after compiling the source, unless
sys.dont_write_bytecode, and PyZipFile.writepy stores it.  SourceLoader is
CPython's (importlib._bootstrap_external), and SourceFileLoader's get_code,
source_to_code, path_stats, set_data and _cache_bytecode are its functions
(PySourceFileLoader.extension.st).

The test loads tests/python/pyc_source_loader.py and compares every check
with CPython's answer."
Class {
	#name : 'PycSourceLoaderTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PycSourceLoaderTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
PycSourceLoaderTestCase >> fixtureModuleName [

	^ 'pyc_source_loader'

]

{ #category : 'Grail-Fixture' }
PycSourceLoaderTestCase >> fixturePath [

	^ 'tests/python/pyc_source_loader.py'

]
