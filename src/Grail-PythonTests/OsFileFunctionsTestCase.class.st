"os.link, os.chown, os.statvfs and the other file and descriptor functions of
#3615."
Class {
	#name : 'OsFileFunctionsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsFileFunctionsTestCase >> fixtureCheckCount [

	^ 106

]

{ #category : 'Grail-Fixture' }
OsFileFunctionsTestCase >> fixtureModuleName [

	^ 'os_file_functions'

]

{ #category : 'Grail-Fixture' }
OsFileFunctionsTestCase >> fixturePath [

	^ 'tests/python/os_file_functions.py'

]

{ #category : 'Grail-Fixture' }
OsFileFunctionsTestCase >> fixtureResultsName [

	^ #'r'

]
