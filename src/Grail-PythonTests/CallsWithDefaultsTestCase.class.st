"
A call that leaves defaults out, on an instance or on a module, goes on meaning what
the name means now: no method takes just the arguments given, and the miss goes to
what the last call came to (PythonInstance and module >> doesNotUnderstand:args:envId:).

The test loads tests/python/calls_with_defaults.py and compares every check with
CPython's answer.
"
Class {
	#name : 'CallsWithDefaultsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CallsWithDefaultsTestCase >> fixtureCheckCount [

	^ 22

]

{ #category : 'Grail-Fixture' }
CallsWithDefaultsTestCase >> fixtureModuleName [

	^ 'calls_with_defaults'

]

{ #category : 'Grail-Fixture' }
CallsWithDefaultsTestCase >> fixturePath [

	^ 'tests/python/calls_with_defaults.py'

]
