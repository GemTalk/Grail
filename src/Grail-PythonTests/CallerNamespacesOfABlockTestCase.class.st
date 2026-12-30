"
eval() and exec() given no namespaces find the caller's inside a loop, a try or
a with, where one call runs several blocks (#3625).

The test loads tests/python/caller_namespaces_of_a_block.py and compares every
check with CPython's answer.
"
Class {
	#name : 'CallerNamespacesOfABlockTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CallerNamespacesOfABlockTestCase >> fixtureCheckCount [

	^ 115

]

{ #category : 'Grail-Fixture' }
CallerNamespacesOfABlockTestCase >> fixtureModuleName [

	^ 'caller_namespaces_of_a_block'

]

{ #category : 'Grail-Fixture' }
CallerNamespacesOfABlockTestCase >> fixturePath [

	^ 'tests/python/caller_namespaces_of_a_block.py'

]
