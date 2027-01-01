"
A __del__ assigned to a class, in its body or later, runs when the collector finds
an instance dead, as a def does (Object >> ___grailRunDel___).

The test loads tests/python/assigned_del.py and compares every check with CPython's
answer.
"
Class {
	#name : 'AssignedDelTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AssignedDelTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
AssignedDelTestCase >> fixtureModuleName [

	^ 'assigned_del'

]

{ #category : 'Grail-Fixture' }
AssignedDelTestCase >> fixturePath [

	^ 'tests/python/assigned_del.py'

]
