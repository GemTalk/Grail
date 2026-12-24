"A __slots__ entry named for a special method is used by the implicit
protocol: with ``__slots__ = '__call__''' and ``c.__call__ = f'', ``c(x)''
calls f(x), and likewise len(), iter(), bool(), a subscript, ``in'' and
repr() for their slots (#3167).  test_inspect's
test_signature_on_callable_objects, subtest MemberDescriptorType.

The test loads tests/python/dunder_slots.py and compares every check with
CPython's answer."
Class {
	#name : 'DunderSlotsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DunderSlotsTestCase >> fixtureCheckCount [

	^ 21

]

{ #category : 'Grail-Fixture' }
DunderSlotsTestCase >> fixtureModuleName [

	^ 'dunder_slots'

]

{ #category : 'Grail-Fixture' }
DunderSlotsTestCase >> fixturePath [

	^ 'tests/python/dunder_slots.py'

]

{ #category : 'Grail-Fixture' }
DunderSlotsTestCase >> fixtureResultsName [

	^ #'r'

]
