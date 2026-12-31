"os functions take dir_fd, and os.listdir and os.scandir a descriptor (#3615)."
Class {
	#name : 'OsDirFdTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsDirFdTestCase >> fixtureCheckCount [

	^ 42

]

{ #category : 'Grail-Fixture' }
OsDirFdTestCase >> fixtureModuleName [

	^ 'os_dir_fd'

]

{ #category : 'Grail-Fixture' }
OsDirFdTestCase >> fixturePath [

	^ 'tests/python/os_dir_fd.py'

]

{ #category : 'Grail-Fixture' }
OsDirFdTestCase >> fixtureResultsName [

	^ #'r'

]
