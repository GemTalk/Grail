"
Only a package has a ``__path__'' -- any other module's is CPython's
AttributeError or its own __getattr__ -- and a package's is a list, the same
object as its spec's submodule_search_locations.  json and html, Smalltalk
modules that CPython ships as packages, are packages (#2709).

The test loads tests/python/module_path_only_on_packages.py and compares every
check with CPython's answer.
"
Class {
	#name : 'ModulePathOnlyOnPackagesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModulePathOnlyOnPackagesTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
ModulePathOnlyOnPackagesTestCase >> fixtureModuleName [

	^ 'modulepathonlyonpackages'

]

{ #category : 'Grail-Fixture' }
ModulePathOnlyOnPackagesTestCase >> fixturePath [

	^ 'tests/python/module_path_only_on_packages.py'

]
