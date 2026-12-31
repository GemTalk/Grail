"The os functions only Linux has: copy_file_range, splice, eventfd, extended attributes and more (#3615)."
Class {
	#name : 'OsLinuxFunctionsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsLinuxFunctionsTestCase >> fixtureCheckCount [

	^ 27

]

{ #category : 'Grail-Fixture' }
OsLinuxFunctionsTestCase >> fixtureModuleName [

	^ 'os_linux_functions'

]

{ #category : 'Grail-Fixture' }
OsLinuxFunctionsTestCase >> fixturePath [

	^ 'tests/python/os_linux_functions.py'

]

{ #category : 'Grail-Fixture' }
OsLinuxFunctionsTestCase >> fixtureResultsName [

	^ #'r'

]
