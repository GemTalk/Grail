"A comprehension's clauses after the items of a subscript, ``a[b, c for x in
y]'', get the errors that they get in a list (#3270).

The test loads tests/python/comprehension_in_a_subscript.py and compares every
check with CPython's answer."
Class {
	#name : 'ComprehensionInASubscriptTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ComprehensionInASubscriptTestCase >> fixtureCheckCount [

	^ 49

]

{ #category : 'Grail-Fixture' }
ComprehensionInASubscriptTestCase >> fixtureModuleName [

	^ 'comprehension_in_a_subscript'

]

{ #category : 'Grail-Fixture' }
ComprehensionInASubscriptTestCase >> fixturePath [

	^ 'tests/python/comprehension_in_a_subscript.py'

]
