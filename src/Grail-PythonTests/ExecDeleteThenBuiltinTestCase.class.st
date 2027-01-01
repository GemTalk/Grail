"exec'd source that binds a builtin's name and deletes it reads the builtin again (#3678)."
Class {
	#name : 'ExecDeleteThenBuiltinTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecDeleteThenBuiltinTestCase >> fixtureCheckCount [

	^ 24

]

{ #category : 'Grail-Fixture' }
ExecDeleteThenBuiltinTestCase >> fixtureModuleName [

	^ 'exec_delete_then_builtin'

]

{ #category : 'Grail-Fixture' }
ExecDeleteThenBuiltinTestCase >> fixturePath [

	^ 'tests/python/exec_delete_then_builtin.py'

]

{ #category : 'Grail-Fixture' }
ExecDeleteThenBuiltinTestCase >> fixtureResultsName [

	^ #'r'

]
