"
A class reads its metaclass's functions and descriptors bound to itself, and finds its
class methods and static methods, however and whenever they got there (#2475, #2605,
#3115).

The test loads tests/python/reads_through_a_metaclass.py and compares every check
with CPython's answer.
"
Class {
	#name : 'ReadsThroughAMetaclassTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ReadsThroughAMetaclassTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
ReadsThroughAMetaclassTestCase >> fixtureModuleName [

	^ 'reads_through_a_metaclass'

]

{ #category : 'Grail-Fixture' }
ReadsThroughAMetaclassTestCase >> fixturePath [

	^ 'tests/python/reads_through_a_metaclass.py'

]
