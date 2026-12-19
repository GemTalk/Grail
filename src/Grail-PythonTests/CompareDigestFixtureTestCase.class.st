"_operator._compare_digest answers and refuses as CPython's C function does:
which error a mixed or bufferless pair raises, non-ASCII strings, a memoryview
of more than one dimension.

The test loads tests/python/operator_compare_digest.py and compares every check
with CPython's answer."
Class {
	#name : 'CompareDigestFixtureTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CompareDigestFixtureTestCase >> fixtureCheckCount [

	^ 24

]

{ #category : 'Grail-Fixture' }
CompareDigestFixtureTestCase >> fixtureModuleName [

	^ 'operator_compare_digest'

]

{ #category : 'Grail-Fixture' }
CompareDigestFixtureTestCase >> fixturePath [

	^ 'tests/python/operator_compare_digest.py'

]

{ #category : 'Grail-Fixture' }
CompareDigestFixtureTestCase >> fixtureResultsName [

	^ #'r'

]
