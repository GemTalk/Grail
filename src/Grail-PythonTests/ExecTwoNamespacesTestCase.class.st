"exec() and eval() with two namespaces, or with one that is no plain dict (#2401, #3023, #3800)."
Class {
	#name : 'ExecTwoNamespacesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecTwoNamespacesTestCase >> fixtureCheckCount [

	^ 100

]

{ #category : 'Grail-Fixture' }
ExecTwoNamespacesTestCase >> fixtureModuleName [

	^ 'exec_two_namespaces'

]

{ #category : 'Grail-Fixture' }
ExecTwoNamespacesTestCase >> fixturePath [

	^ 'tests/python/exec_two_namespaces.py'

]

{ #category : 'Grail-Fixture' }
ExecTwoNamespacesTestCase >> fixtureResultsName [

	^ #'r'

]
