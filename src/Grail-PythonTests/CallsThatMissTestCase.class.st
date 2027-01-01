"
``Cls.m(x, 1)'' and a classmethod or staticmethod called on an instance go on
meaning what the name means now, after Grail has remembered what such a call came
to (#3999; PyKnownCall, Behavior >> doesNotUnderstand:args:envId:).

The test loads tests/python/calls_that_miss.py and compares every check with
CPython's answer.
"
Class {
	#name : 'CallsThatMissTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CallsThatMissTestCase >> fixtureCheckCount [

	^ 28

]

{ #category : 'Grail-Fixture' }
CallsThatMissTestCase >> fixtureModuleName [

	^ 'calls_that_miss'

]

{ #category : 'Grail-Fixture' }
CallsThatMissTestCase >> fixturePath [

	^ 'tests/python/calls_that_miss.py'

]
