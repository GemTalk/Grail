"What a flag class makes of an int that is no member's value, under each
boundary: the call, ``~member'', an IntFlag's operators, and the name and
length of what they answer.

The test loads tests/python/flag_boundaries.py and compares every check with
CPython's answer."
Class {
	#name : 'FlagBoundariesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FlagBoundariesTestCase >> fixtureCheckCount [

	^ 128

]

{ #category : 'Grail-Fixture' }
FlagBoundariesTestCase >> fixtureModuleName [

	^ 'flag_boundaries'

]

{ #category : 'Grail-Fixture' }
FlagBoundariesTestCase >> fixturePath [

	^ 'tests/python/flag_boundaries.py'

]
