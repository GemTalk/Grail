"What subprocess hands to the child, and what it refuses, compared with CPython
3.14 (tests/python/subprocess_arguments.py): #3870, #3871 and #3872."
Class {
	#name : 'SubprocessArgumentsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SubprocessArgumentsTestCase >> fixtureCheckCount [

	^ 77

]

{ #category : 'Grail-Fixture' }
SubprocessArgumentsTestCase >> fixtureModuleName [

	^ 'subprocess_arguments'

]

{ #category : 'Grail-Fixture' }
SubprocessArgumentsTestCase >> fixturePath [

	^ 'tests/python/subprocess_arguments.py'

]
