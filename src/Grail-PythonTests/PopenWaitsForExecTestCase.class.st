"Popen returns once the child has called exec (#3638), as CPython's does.

Before that the child still has the gem's signal handlers, so a signal sent at
once was lost (SIGSTOP) or ran the gem's fault report (SIGBUS, SIGSEGV)."
Class {
	#name : 'PopenWaitsForExecTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PopenWaitsForExecTestCase >> fixtureCheckCount [

	^ 5

]

{ #category : 'Grail-Fixture' }
PopenWaitsForExecTestCase >> fixtureModuleName [

	^ 'popen_waits_for_exec'

]

{ #category : 'Grail-Fixture' }
PopenWaitsForExecTestCase >> fixturePath [

	^ 'tests/python/popen_waits_for_exec.py'

]

{ #category : 'Grail-Fixture' }
PopenWaitsForExecTestCase >> fixtureResultsName [

	^ #'r'

]
