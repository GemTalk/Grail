"Paths longer than GemStone's file primitives take (#3695)."
Class {
	#name : 'OsPathsTooLongTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsPathsTooLongTestCase >> fixtureCheckCount [

	^ 3

]

{ #category : 'Grail-Fixture' }
OsPathsTooLongTestCase >> fixtureModuleName [

	^ 'os_paths_too_long'

]

{ #category : 'Grail-Fixture' }
OsPathsTooLongTestCase >> fixturePath [

	^ 'tests/python/os_paths_too_long.py'

]

{ #category : 'Grail-Fixture' }
OsPathsTooLongTestCase >> fixtureResultsName [

	^ #'r'

]
