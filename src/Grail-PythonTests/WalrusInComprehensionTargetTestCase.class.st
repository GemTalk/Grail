"An assignment expression inside a comprehension's target is refused, as in
``[a for (b := c)[1] in z]'' (#3725).  Grail checked only the iterables, the
conditions and the element, so it compiled.

The test loads tests/python/walrus_in_comprehension_target.py and compares
every check with CPython's answer."
Class {
	#name : 'WalrusInComprehensionTargetTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
WalrusInComprehensionTargetTestCase >> fixtureCheckCount [

	^ 39

]

{ #category : 'Grail-Fixture' }
WalrusInComprehensionTargetTestCase >> fixtureModuleName [

	^ 'walrus_in_comprehension_target'

]

{ #category : 'Grail-Fixture' }
WalrusInComprehensionTargetTestCase >> fixturePath [

	^ 'tests/python/walrus_in_comprehension_target.py'

]
