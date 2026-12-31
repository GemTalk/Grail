"Differences CPython's test_os and test_posix found in os (#3615)."
Class {
	#name : 'OsTestOsFindingsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsTestOsFindingsTestCase >> fixtureCheckCount [

	^ 29

]

{ #category : 'Grail-Fixture' }
OsTestOsFindingsTestCase >> fixtureModuleName [

	^ 'os_test_os_findings'

]

{ #category : 'Grail-Fixture' }
OsTestOsFindingsTestCase >> fixturePath [

	^ 'tests/python/os_test_os_findings.py'

]

{ #category : 'Grail-Fixture' }
OsTestOsFindingsTestCase >> fixtureResultsName [

	^ #'r'

]
