"inspect's predicates see through functools.partialmethod and partial, read
markcoroutinefunction's marker through methods (and mark a classmethod's or
staticmethod's function), ask the type for __await__, count what
functools.singledispatch answers as a routine, and read a class's own
__abstractmethods__.  test_inspect's test_isawaitable, test_iscoroutine,
test_isroutine_singledispatch and test_isabstract_during_init_subclass.

The test loads tests/python/inspect_predicates_through_wrappers.py and
compares every check with CPython's answer."
Class {
	#name : 'InspectPredicatesThroughWrappersTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
InspectPredicatesThroughWrappersTestCase >> fixtureCheckCount [

	^ 24

]

{ #category : 'Grail-Fixture' }
InspectPredicatesThroughWrappersTestCase >> fixtureModuleName [

	^ 'inspect_predicates_through_wrappers'

]

{ #category : 'Grail-Fixture' }
InspectPredicatesThroughWrappersTestCase >> fixturePath [

	^ 'tests/python/inspect_predicates_through_wrappers.py'

]

{ #category : 'Grail-Fixture' }
InspectPredicatesThroughWrappersTestCase >> fixtureResultsName [

	^ #'r'

]
