"A subclass operator that answers NotImplemented leaves the operation to the
built-in type on the right (``Counter(a=2) | {'a': 1}'' is a dict), where it
was a TypeError.  See Object >> ___baseOperator___:reflected:with:.

The test loads tests/python/declined_operator_falls_to_the_builtin.py and
compares every check with CPython's answer."
Class {
	#name : 'DeclinedOperatorTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DeclinedOperatorTestCase >> fixtureCheckCount [

	^ 139

]

{ #category : 'Grail-Fixture' }
DeclinedOperatorTestCase >> fixtureModuleName [

	^ 'declined_operator_falls_to_the_builtin'

]

{ #category : 'Grail-Fixture' }
DeclinedOperatorTestCase >> fixturePath [

	^ 'tests/python/declined_operator_falls_to_the_builtin.py'

]

{ #category : 'Grail-Fixture' }
DeclinedOperatorTestCase >> fixtureResultsName [

	^ #'r'

]
