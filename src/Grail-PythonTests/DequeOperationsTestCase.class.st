"collections.deque answers and refuses what CPython's does: an insert into a full
deque leaves it alone, a change during a comparison or a walk is noticed, slices
are refused and __index__ objects taken (#4076).

The test loads tests/python/deque_operations_match_cpython.py and compares every
check with CPython's answer."
Class {
	#name : 'DequeOperationsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DequeOperationsTestCase >> fixtureCheckCount [

	^ 125

]

{ #category : 'Grail-Fixture' }
DequeOperationsTestCase >> fixtureModuleName [

	^ 'deque_operations_match_cpython'

]

{ #category : 'Grail-Fixture' }
DequeOperationsTestCase >> fixturePath [

	^ 'tests/python/deque_operations_match_cpython.py'

]

{ #category : 'Grail-Fixture' }
DequeOperationsTestCase >> fixtureResultsName [

	^ #r

]
