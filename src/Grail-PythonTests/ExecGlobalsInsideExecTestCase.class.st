"``exec(src, globals())'' made by code that is itself running under an exec
runs in the outer exec's namespace.  globals() there answers a view of the
outer doit's scope, and an exec handed that view ran in a scope of its own, so
what the inner source bound never reached the outer source or its dict
(#2962).

The test loads tests/python/exec_globals_inside_exec.py and compares every
check with CPython's answer."
Class {
	#name : 'ExecGlobalsInsideExecTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecGlobalsInsideExecTestCase >> fixtureCheckCount [

	^ 19

]

{ #category : 'Grail-Fixture' }
ExecGlobalsInsideExecTestCase >> fixtureModuleName [

	^ 'exec_globals_inside_exec'

]

{ #category : 'Grail-Fixture' }
ExecGlobalsInsideExecTestCase >> fixturePath [

	^ 'tests/python/exec_globals_inside_exec.py'

]
