"importlib._bootstrap exists, and importlib._bootstrap_external has the names
callers outside the import system read.

Grail had no importlib._bootstrap, so importlib._bootstrap._load(spec) (pydoc's
importfile, test_importlib's test_spec), _exec and _find_spec raised, and
from importlib._bootstrap_external import NamespaceLoader failed
(test_unittest's test_discovery).  Also checked: spec_from_file_location makes
its location absolute, and machinery.SourceFileLoader executes its module.

The test loads tests/python/importlib_bootstrap_names.py and compares every
check with CPython's answer."
Class {
	#name : 'ImportlibBootstrapNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ImportlibBootstrapNamesTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
ImportlibBootstrapNamesTestCase >> fixtureModuleName [

	^ 'importlib_bootstrap_names'

]

{ #category : 'Grail-Fixture' }
ImportlibBootstrapNamesTestCase >> fixturePath [

	^ 'tests/python/importlib_bootstrap_names.py'

]
