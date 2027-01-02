"
A generator or a frame of a function whose __code__ a program has replaced reports the new code (BoundMethod class >> ___noteAssignedCode___:of:, #3680).
"
Class {
	#name : 'AssignedCodeRunsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AssignedCodeRunsTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
AssignedCodeRunsTestCase >> fixtureModuleName [

	^ 'assigned_code_runs'

]

{ #category : 'Grail-Fixture' }
AssignedCodeRunsTestCase >> fixturePath [

	^ 'tests/python/assigned_code_runs.py'

]

{ #category : 'Grail-Fixture' }
AssignedCodeRunsTestCase >> fixtureResultsName [

	^ #'r'

]
