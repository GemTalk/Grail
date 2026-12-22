"importlib.reload of a namespace package finds its portions again.

A namespace package has no file: its __file__ is None.  CPython's reload
finds the package's spec again and resets __spec__ and __path__ from it, so a
portion added to sys.path since the import joins __path__, and a package whose
portions are all gone raises ModuleNotFoundError.  Grail's reload opened
__file__ as a path, and None stopped the program with an error no except
caught (#2991).

The test loads tests/python/reload_namespace_package.py and compares every
check with CPython's answer."
Class {
	#name : 'ReloadNamespacePackageTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ReloadNamespacePackageTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
ReloadNamespacePackageTestCase >> fixtureModuleName [

	^ 'reload_namespace_package'

]

{ #category : 'Grail-Fixture' }
ReloadNamespacePackageTestCase >> fixturePath [

	^ 'tests/python/reload_namespace_package.py'

]
