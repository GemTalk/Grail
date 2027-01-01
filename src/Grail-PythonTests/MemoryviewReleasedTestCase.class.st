"A released memoryview refuses its attributes, and one that hash(), hex(), an
index or a stored value releases while it is being used is refused or reads
what it was over, as CPython's does (#3081).  A view is not pickled, either.

The test loads tests/python/memoryview_released.py and compares every check
with CPython's answer."
Class {
	#name : 'MemoryviewReleasedTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MemoryviewReleasedTestCase >> fixtureCheckCount [

	^ 81

]

{ #category : 'Grail-Fixture' }
MemoryviewReleasedTestCase >> fixtureModuleName [

	^ 'memoryview_released'

]

{ #category : 'Grail-Fixture' }
MemoryviewReleasedTestCase >> fixturePath [

	^ 'tests/python/memoryview_released.py'

]

{ #category : 'Grail-Fixture' }
MemoryviewReleasedTestCase >> fixtureResultsName [

	^ #'r'

]
