"A namespace package deleted from sys.modules is built again by the next
import, without the submodules the old one held, as in CPython (#3572).  Grail
answered the package its parent still held, which is meant for a session's
first import of a deployed one (#1239), so a from-import in the new package
found the old submodule and did not run its body (test_import's
test_crossreference2).

The test loads tests/python/namespace_package_reimport.py and compares every
check with CPython's answer: a new package object, a submodule that runs again,
a cycle after the same modules loaded, a namespace package inside another, two
deletions, no deletion, and a from-import that finds the parent's attribute.
The deployed case is in tests/scripts/runNamespacePackageBindTest.gs."
Class {
	#name : 'NamespacePackageReimportTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NamespacePackageReimportTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
NamespacePackageReimportTestCase >> fixtureModuleName [

	^ 'namespace_package_reimport'

]

{ #category : 'Grail-Fixture' }
NamespacePackageReimportTestCase >> fixturePath [

	^ 'tests/python/namespace_package_reimport.py'

]
