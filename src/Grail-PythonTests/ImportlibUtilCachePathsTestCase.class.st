"importlib.util's cache_from_source, source_from_cache, decode_source and
resolve_name answer what CPython 3.14.8's do, sys.pycache_prefix and the
deprecated debug_override included.

The test loads tests/python/importlib_util_cache_paths.py and compares every
check with CPython's answer."
Class {
	#name : 'ImportlibUtilCachePathsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ImportlibUtilCachePathsTestCase >> fixtureCheckCount [

	^ 66

]

{ #category : 'Grail-Fixture' }
ImportlibUtilCachePathsTestCase >> fixtureModuleName [

	^ 'importlib_util_cache_paths'

]

{ #category : 'Grail-Fixture' }
ImportlibUtilCachePathsTestCase >> fixturePath [

	^ 'tests/python/importlib_util_cache_paths.py'

]
