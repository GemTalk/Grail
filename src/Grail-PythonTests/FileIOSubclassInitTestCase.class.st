"A FileIO subclass whose __init__ calls super().__init__(...) opens the file
there (#3664).  Grail's FileIO had no __init__, so it was never opened.

The test loads tests/python/fileio_subclass_init.py and compares every check with CPython's
answer."
Class {
	#name : 'FileIOSubclassInitTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FileIOSubclassInitTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
FileIOSubclassInitTestCase >> fixtureModuleName [

	^ 'fileio_subclass_init'

]

{ #category : 'Grail-Fixture' }
FileIOSubclassInitTestCase >> fixturePath [

	^ 'tests/python/fileio_subclass_init.py'

]

{ #category : 'Grail-Fixture' }
FileIOSubclassInitTestCase >> fixtureResultsName [

	^ #'r'

]
