"What CPython's test_configparser, test_binascii, test_fileio, test_multibytecodec and test_rlcompleter found in Grail (#3761)."
Class {
	#name : 'CpythonTestFilesFindingsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CpythonTestFilesFindingsTestCase >> fixtureCheckCount [

	^ 37

]

{ #category : 'Grail-Fixture' }
CpythonTestFilesFindingsTestCase >> fixtureModuleName [

	^ 'cpython_test_files_findings'

]

{ #category : 'Grail-Fixture' }
CpythonTestFilesFindingsTestCase >> fixturePath [

	^ 'tests/python/cpython_test_files_findings.py'

]

{ #category : 'Grail-Fixture' }
CpythonTestFilesFindingsTestCase >> fixtureResultsName [

	^ #'r'

]
