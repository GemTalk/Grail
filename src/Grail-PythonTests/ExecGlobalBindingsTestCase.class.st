"In code exec() runs, every way to bind a name obeys its ``global'' declaration (#3798)."
Class {
	#name : 'ExecGlobalBindingsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecGlobalBindingsTestCase >> fixtureCheckCount [

	^ 37

]

{ #category : 'Grail-Fixture' }
ExecGlobalBindingsTestCase >> fixtureModuleName [

	^ 'exec_global_bindings'

]

{ #category : 'Grail-Fixture' }
ExecGlobalBindingsTestCase >> fixturePath [

	^ 'tests/python/exec_global_bindings.py'

]

{ #category : 'Grail-Fixture' }
ExecGlobalBindingsTestCase >> fixtureResultsName [

	^ #'r'

]
