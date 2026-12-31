"A name exec'd source declares ``global'', when the exec has separate locals: it is
read from the globals and stored there, whatever the locals hold (#3793)."
Class {
	#name : 'ExecGlobalSeparateLocalsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecGlobalSeparateLocalsTestCase >> fixtureCheckCount [

	^ 124

]

{ #category : 'Grail-Fixture' }
ExecGlobalSeparateLocalsTestCase >> fixtureModuleName [

	^ 'exec_global_separate_locals'

]

{ #category : 'Grail-Fixture' }
ExecGlobalSeparateLocalsTestCase >> fixturePath [

	^ 'tests/python/exec_global_separate_locals.py'

]

{ #category : 'Grail-Fixture' }
ExecGlobalSeparateLocalsTestCase >> fixtureResultsName [

	^ #'r'

]
