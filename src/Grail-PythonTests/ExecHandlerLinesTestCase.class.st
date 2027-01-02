"
A frame at the top level of exec'd code says the line that runs, inside an
except, finally or with block too (#3876).
"
Class {
	#name : 'ExecHandlerLinesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecHandlerLinesTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
ExecHandlerLinesTestCase >> fixtureModuleName [

	^ 'exec_handler_lines'

]

{ #category : 'Grail-Fixture' }
ExecHandlerLinesTestCase >> fixturePath [

	^ 'tests/python/exec_handler_lines.py'

]

{ #category : 'Grail-Fixture' }
ExecHandlerLinesTestCase >> fixtureResultsName [

	^ #'r'

]
