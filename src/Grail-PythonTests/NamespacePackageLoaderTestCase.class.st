"A namespace package's loader is importlib.machinery.NamespaceLoader.

CPython gives a namespace package, whose spec has no loader, a
NamespaceLoader in _init_module_attrs, stored as both __spec__.loader and
__loader__.  The module's repr is built from it, and importlib.abc registers
the class as an InspectLoader.  Grail left both None, so the repr lacked
(namespace) from [...] and isinstance tests for the loader answered False
(#2990).

The test loads tests/python/namespace_package_loader.py and compares every
check with CPython's answer."
Class {
	#name : 'NamespacePackageLoaderTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NamespacePackageLoaderTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
NamespacePackageLoaderTestCase >> fixtureModuleName [

	^ 'namespace_package_loader'

]

{ #category : 'Grail-Fixture' }
NamespacePackageLoaderTestCase >> fixturePath [

	^ 'tests/python/namespace_package_loader.py'

]
