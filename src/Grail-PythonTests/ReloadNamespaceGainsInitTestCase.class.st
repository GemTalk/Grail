"importlib.reload of a namespace package that has gained an __init__.py
reloads it as that regular package, on the same module object, as CPython's
does: the module takes the __init__.py's __file__, loader, __cached__ and
__path__, and its names (#3237).  It used to find the portions again and stay
a namespace package.  importlib >> reload: now relocates such a package to its
source and rebuilds it as a module whose source changed.

The test loads tests/python/reload_namespace_gains_init.py and compares every
check with CPython's answer."
Class {
	#name : 'ReloadNamespaceGainsInitTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ReloadNamespaceGainsInitTestCase >> fixtureCheckCount [

	^ 5

]

{ #category : 'Grail-Fixture' }
ReloadNamespaceGainsInitTestCase >> fixtureModuleName [

	^ 'reload_namespace_gains_init'

]

{ #category : 'Grail-Fixture' }
ReloadNamespaceGainsInitTestCase >> fixturePath [

	^ 'tests/python/reload_namespace_gains_init.py'

]
