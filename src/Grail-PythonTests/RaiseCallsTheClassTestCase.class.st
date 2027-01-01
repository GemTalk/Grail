"
raise C(...) and raise C call the class, so a metaclass's __call__ runs and
decides what is raised (#4119).

The test loads tests/python/raise_calls_the_class.py and compares every check
with CPython's answer.
"
Class {
	#name : 'RaiseCallsTheClassTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RaiseCallsTheClassTestCase >> fixtureCheckCount [

	^ 6

]

{ #category : 'Grail-Fixture' }
RaiseCallsTheClassTestCase >> fixtureModuleName [

	^ 'raise_calls_the_class'

]

{ #category : 'Grail-Fixture' }
RaiseCallsTheClassTestCase >> fixturePath [

	^ 'tests/python/raise_calls_the_class.py'

]
