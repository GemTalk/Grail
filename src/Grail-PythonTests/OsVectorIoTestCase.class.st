"os.pread, os.readv, os.getloadavg and their kin (#3615)."
Class {
	#name : 'OsVectorIoTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsVectorIoTestCase >> fixtureCheckCount [

	^ 52

]

{ #category : 'Grail-Fixture' }
OsVectorIoTestCase >> fixtureModuleName [

	^ 'os_vector_io'

]

{ #category : 'Grail-Fixture' }
OsVectorIoTestCase >> fixturePath [

	^ 'tests/python/os_vector_io.py'

]

{ #category : 'Grail-Fixture' }
OsVectorIoTestCase >> fixtureResultsName [

	^ #'r'

]
