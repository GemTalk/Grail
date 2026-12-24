"importlib.util.spec_from_loader and spec_from_file_location build the
specs CPython's do: a loader that answers get_filename and was given no
origin gets spec_from_file_location's spec, with a location, a cached path
and, for a package, the file's directory; any other spec has no location,
and its origin is the one given or the loader's _ORIGIN.  A source file
given no loader gets a SourceFileLoader for that name and path.

The test loads tests/python/spec_factories.py and compares every check with
CPython's answer."
Class {
	#name : 'SpecFactoriesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SpecFactoriesTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
SpecFactoriesTestCase >> fixtureModuleName [

	^ 'spec_factories'

]

{ #category : 'Grail-Fixture' }
SpecFactoriesTestCase >> fixturePath [

	^ 'tests/python/spec_factories.py'

]
