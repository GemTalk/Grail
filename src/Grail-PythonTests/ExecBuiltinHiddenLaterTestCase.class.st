"A global stored later hides a builtin from code exec() ran before (#3794)."
Class {
	#name : 'ExecBuiltinHiddenLaterTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecBuiltinHiddenLaterTestCase >> fixtureCheckCount [

	^ 61

]

{ #category : 'Grail-Fixture' }
ExecBuiltinHiddenLaterTestCase >> fixtureModuleName [

	^ 'exec_builtin_hidden_later'

]

{ #category : 'Grail-Fixture' }
ExecBuiltinHiddenLaterTestCase >> fixturePath [

	^ 'tests/python/exec_builtin_hidden_later.py'

]

{ #category : 'Grail-Fixture' }
ExecBuiltinHiddenLaterTestCase >> fixtureResultsName [

	^ #'r'

]
