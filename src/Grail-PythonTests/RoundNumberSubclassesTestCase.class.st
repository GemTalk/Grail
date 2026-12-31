"round() of an instance of an int or float subclass rounds the number it wraps, as
CPython does: halves to even, and a plain int or float back (#3849).

The test loads tests/python/round_number_subclasses.py and compares every check
with CPython's answer."
Class {
	#name : 'RoundNumberSubclassesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RoundNumberSubclassesTestCase >> fixtureCheckCount [

	^ 32

]

{ #category : 'Grail-Fixture' }
RoundNumberSubclassesTestCase >> fixtureModuleName [

	^ 'round_number_subclasses'

]

{ #category : 'Grail-Fixture' }
RoundNumberSubclassesTestCase >> fixturePath [

	^ 'tests/python/round_number_subclasses.py'

]
