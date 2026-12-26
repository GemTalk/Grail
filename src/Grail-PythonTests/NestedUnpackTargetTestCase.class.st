"A tuple nested in a for statement's or a comprehension's target is unpacked
as the outer one is: too many or too few values raise CPython's ValueError,
and an iterator is unpacked through its iterator.  Grail checked only the
outer level, and read a nested tuple's elements off the outer subscript, so
it dropped extra values, raised IndexError for too few and TypeError for an
iterator (#3277).

The test loads tests/python/nested_unpack_target.py and compares every check
with CPython's answer."
Class {
	#name : 'NestedUnpackTargetTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NestedUnpackTargetTestCase >> fixtureCheckCount [

	^ 58

]

{ #category : 'Grail-Fixture' }
NestedUnpackTargetTestCase >> fixtureModuleName [

	^ 'nested_unpack_target'

]

{ #category : 'Grail-Fixture' }
NestedUnpackTargetTestCase >> fixturePath [

	^ 'tests/python/nested_unpack_target.py'

]
