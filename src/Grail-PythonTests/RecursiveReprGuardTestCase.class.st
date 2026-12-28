"The guards that stop a recursive repr() -- reprlib.recursive_repr's, and the
ones collections.deque, defaultdict's factory and ast keep -- behave as
CPython's: each decorated function guards on its own, a cycle prints the fill
value, and the guard is empty again after the repr, even after an exception.
They are kept per session since #2939 (a committed guard set was written by
every repr()); tests/scripts/runCommittedHandlesTest.gs checks the write.

The test loads tests/python/a_recursive_repr_guard_is_per_wrapper.py and
compares every check with CPython's answer."
Class {
	#name : 'RecursiveReprGuardTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RecursiveReprGuardTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
RecursiveReprGuardTestCase >> fixtureModuleName [

	^ 'a_recursive_repr_guard_is_per_wrapper'

]

{ #category : 'Grail-Fixture' }
RecursiveReprGuardTestCase >> fixturePath [

	^ 'tests/python/a_recursive_repr_guard_is_per_wrapper.py'

]
