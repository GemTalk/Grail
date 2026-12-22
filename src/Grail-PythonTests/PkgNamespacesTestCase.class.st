"What test_pkg asks of imports and namespaces (#2735, #2736).

A directory holding both t4.py and a package t4/ imports the package, as
CPython's FileFinder does; a module file still beats a directory with no
__init__.py, in importlib.machinery's PathFinder too.  Every module built from
source has __doc__ in its namespace, None without a docstring.  And exec(code,
g, l) or eval(code, g, l) has locals(), vars() and a bare dir() list l alone,
with locals() answering l itself.

The test loads tests/python/pkg_namespaces.py and compares every check with
CPython's answer."
Class {
	#name : 'PkgNamespacesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PkgNamespacesTestCase >> fixtureCheckCount [

	^ 25

]

{ #category : 'Grail-Fixture' }
PkgNamespacesTestCase >> fixtureModuleName [

	^ 'pkgnamespaces'

]

{ #category : 'Grail-Fixture' }
PkgNamespacesTestCase >> fixturePath [

	^ 'tests/python/pkg_namespaces.py'

]
