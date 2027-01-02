"A chained comparison whose comparisons answer objects that are not bools.

The test loads tests/python/chained_comparison_any_result.py and compares every check with CPython's
answer."
Class {
	#name : 'ChainedComparisonAnyResultTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ChainedComparisonAnyResultTestCase >> fixtureCheckCount [

	^ 32

]

{ #category : 'Grail-Fixture' }
ChainedComparisonAnyResultTestCase >> fixtureModuleName [

	^ 'chained_comparison_any_result'

]

{ #category : 'Grail-Fixture' }
ChainedComparisonAnyResultTestCase >> fixturePath [

	^ 'tests/python/chained_comparison_any_result.py'

]

{ #category : 'Grail-Fixture' }
ChainedComparisonAnyResultTestCase >> fixtureResultsName [

	^ #'r'

]
