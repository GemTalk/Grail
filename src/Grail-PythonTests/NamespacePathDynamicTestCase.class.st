"A namespace package's __path__ follows the path it was found on.

CPython's namespace __path__ is a _NamespacePath: when it is read after its
parent path (sys.path, or the parent package's __path__) has changed, or
after importlib.invalidate_caches(), it finds its portions again.  Grail's
was a list fixed at the first import, so a portion added to sys.path later
never joined it (#2992).

The test loads tests/python/namespace_path_dynamic.py and compares every
check with CPython's answer."
Class {
	#name : 'NamespacePathDynamicTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NamespacePathDynamicTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
NamespacePathDynamicTestCase >> fixtureModuleName [

	^ 'namespace_path_dynamic'

]

{ #category : 'Grail-Fixture' }
NamespacePathDynamicTestCase >> fixturePath [

	^ 'tests/python/namespace_path_dynamic.py'

]
