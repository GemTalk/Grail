"super().m(a, b, c, d, e) runs the parent's method, however many arguments.

GemStone runs a given method on a given receiver with up to four arguments.
With five or more, super() sent the name to the object, which found the
override making the call and recursed.

The test loads tests/python/super_five_arguments.py and compares every check
with CPython's answer."
Class {
	#name : 'SuperFiveArgumentsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SuperFiveArgumentsTestCase >> fixtureCheckCount [

	^ 96

]

{ #category : 'Grail-Fixture' }
SuperFiveArgumentsTestCase >> fixtureModuleName [

	^ 'superfivearguments'

]

{ #category : 'Grail-Fixture' }
SuperFiveArgumentsTestCase >> fixturePath [

	^ 'tests/python/super_five_arguments.py'

]
