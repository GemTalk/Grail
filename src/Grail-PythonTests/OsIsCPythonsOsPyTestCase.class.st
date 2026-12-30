"os is CPython's os.py, over the Smalltalk module that is its posix (#3615)."
Class {
	#name : 'OsIsCPythonsOsPyTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsIsCPythonsOsPyTestCase >> fixtureCheckCount [

	^ 23

]

{ #category : 'Grail-Fixture' }
OsIsCPythonsOsPyTestCase >> fixtureModuleName [

	^ 'os_is_cpythons_os_py'

]

{ #category : 'Grail-Fixture' }
OsIsCPythonsOsPyTestCase >> fixturePath [

	^ 'tests/python/os_is_cpythons_os_py.py'

]

{ #category : 'Grail-Fixture' }
OsIsCPythonsOsPyTestCase >> fixtureResultsName [

	^ #'r'

]
