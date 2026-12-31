"The dict exec() was given is the namespace its code runs in: a store on either
side is seen from the other at once (#3023, #3530, #3784, #2767)."
Class {
	#name : 'ExecGlobalsAreTheNamespaceTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecGlobalsAreTheNamespaceTestCase >> fixtureCheckCount [

	^ 27

]

{ #category : 'Grail-Fixture' }
ExecGlobalsAreTheNamespaceTestCase >> fixtureModuleName [

	^ 'exec_globals_are_the_namespace'

]

{ #category : 'Grail-Fixture' }
ExecGlobalsAreTheNamespaceTestCase >> fixturePath [

	^ 'tests/python/exec_globals_are_the_namespace.py'

]

{ #category : 'Grail-Fixture' }
ExecGlobalsAreTheNamespaceTestCase >> fixtureResultsName [

	^ #'r'

]
