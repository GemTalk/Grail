"A chained comparison's middle operand -- and a membership test's container
-- lives only while the chain runs, as on CPython's value stack.  Grail kept
it in a hidden temporary of the function until the function returned
(#3310).  The fixture also checks that the chain's value and evaluation
order are unchanged.

The test loads tests/python/chained_compare_lifetime.py and compares every
check with CPython's answer."
Class {
	#name : 'ChainedCompareLifetimeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ChainedCompareLifetimeTestCase >> fixtureCheckCount [

	^ 21

]

{ #category : 'Grail-Fixture' }
ChainedCompareLifetimeTestCase >> fixtureModuleName [

	^ 'chained_compare_lifetime'

]

{ #category : 'Grail-Fixture' }
ChainedCompareLifetimeTestCase >> fixturePath [

	^ 'tests/python/chained_compare_lifetime.py'

]
