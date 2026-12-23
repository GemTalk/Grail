"os.makedirs survives a mkdir that another thread or process won
(os >> ___mkdirUnlessADirectory___:), and importlib.resources.abc.Traversable
is a runtime-checkable Protocol, so zipfile.Path and pathlib.Path are
Traversable without subclassing it: test_zipfile's
test_concurrent_extract_implicit_dir and test_interface.

The test loads tests/python/makedirs_race_and_traversable.py and compares
every check with CPython's answer."
Class {
	#name : 'MakedirsRaceAndTraversableTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MakedirsRaceAndTraversableTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
MakedirsRaceAndTraversableTestCase >> fixtureModuleName [

	^ 'makedirs_race_and_traversable'

]

{ #category : 'Grail-Fixture' }
MakedirsRaceAndTraversableTestCase >> fixturePath [

	^ 'tests/python/makedirs_race_and_traversable.py'

]

{ #category : 'Grail-Fixture' }
MakedirsRaceAndTraversableTestCase >> fixtureResultsName [

	^ #'r'

]
