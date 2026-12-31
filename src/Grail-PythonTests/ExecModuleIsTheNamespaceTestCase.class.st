"A module made by hand is the namespace the code exec() runs in it reads: a store on either side is seen from the other at once (#3784, #2622)."
Class {
	#name : 'ExecModuleIsTheNamespaceTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecModuleIsTheNamespaceTestCase >> fixtureCheckCount [

	^ 20

]

{ #category : 'Grail-Fixture' }
ExecModuleIsTheNamespaceTestCase >> fixtureModuleName [

	^ 'exec_module_is_the_namespace'

]

{ #category : 'Grail-Fixture' }
ExecModuleIsTheNamespaceTestCase >> fixturePath [

	^ 'tests/python/exec_module_is_the_namespace.py'

]

{ #category : 'Grail-Fixture' }
ExecModuleIsTheNamespaceTestCase >> fixtureResultsName [

	^ #'r'

]
