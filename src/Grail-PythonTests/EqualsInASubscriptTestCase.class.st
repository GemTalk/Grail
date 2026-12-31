"An ``='' where ``=='' was probably meant is CPython's hint in a subscript
and in an unparenthesized match subject too, ``a[x = 1]'' and ``match x = 1:''
(#3260).

The test loads tests/python/equals_in_a_subscript.py and compares every check
with CPython's answer."
Class {
	#name : 'EqualsInASubscriptTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
EqualsInASubscriptTestCase >> fixtureCheckCount [

	^ 55

]

{ #category : 'Grail-Fixture' }
EqualsInASubscriptTestCase >> fixtureModuleName [

	^ 'equals_in_a_subscript'

]

{ #category : 'Grail-Fixture' }
EqualsInASubscriptTestCase >> fixturePath [

	^ 'tests/python/equals_in_a_subscript.py'

]
