"What a child of subprocess and os.system starts with, compared with CPython 3.14
(tests/python/subprocess_child_setup.py): #3635, #3900, #3904, #4091 and #4092."
Class {
	#name : 'SubprocessChildSetupTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SubprocessChildSetupTestCase >> fixtureCheckCount [

	^ 29

]

{ #category : 'Grail-Fixture' }
SubprocessChildSetupTestCase >> fixtureModuleName [

	^ 'subprocess_child_setup'

]

{ #category : 'Grail-Fixture' }
SubprocessChildSetupTestCase >> fixturePath [

	^ 'tests/python/subprocess_child_setup.py'

]

{ #category : 'Grail-Fixture' }
SubprocessChildSetupTestCase >> fixtureResultsName [

	^ #'r'

]
