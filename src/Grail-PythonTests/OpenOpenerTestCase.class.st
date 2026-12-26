"open() and io.FileIO() call their opener for the descriptor, as CPython
does (#3246): with the path as given and the open(2) flags of the mode, and
refusing an answer that is not an int (TypeError), is negative (ValueError)
or is not an open descriptor (EBADF).  Grail ignored the argument and opened
the path itself, so a path the opener replaces raised FileNotFoundError.

The test loads tests/python/open_opener.py and compares every check with
CPython's answer."
Class {
	#name : 'OpenOpenerTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OpenOpenerTestCase >> fixtureCheckCount [

	^ 26

]

{ #category : 'Grail-Fixture' }
OpenOpenerTestCase >> fixtureModuleName [

	^ 'open_opener'

]

{ #category : 'Grail-Fixture' }
OpenOpenerTestCase >> fixturePath [

	^ 'tests/python/open_opener.py'

]

{ #category : 'Grail-Fixture' }
OpenOpenerTestCase >> fixtureResultsName [

	^ #'r'

]
