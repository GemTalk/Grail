"pkgutil is CPython 3.14.8's: extend_path, iter_importers, get_data through
the package's loader, and iter_modules and walk_packages over a zip archive
all work through the finders, loaders and zipimporter Grail gives them.

The test loads tests/python/pkgutil_cpython_api.py and compares every check
with CPython's answer."
Class {
	#name : 'PkgutilCpythonApiTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PkgutilCpythonApiTestCase >> fixtureCheckCount [

	^ 6

]

{ #category : 'Grail-Fixture' }
PkgutilCpythonApiTestCase >> fixtureModuleName [

	^ 'pkgutil_cpython_api'

]

{ #category : 'Grail-Fixture' }
PkgutilCpythonApiTestCase >> fixturePath [

	^ 'tests/python/pkgutil_cpython_api.py'

]
