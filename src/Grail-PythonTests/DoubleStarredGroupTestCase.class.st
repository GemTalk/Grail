"CPython's invalid_group names only a whole ``(**expression)'': an error in
the expression is the one raised, and any other parenthesis that opens with
``**'' is plain invalid syntax there (#3514).

The test loads tests/python/double_starred_group.py and compares every check
with CPython's answer."
Class {
	#name : 'DoubleStarredGroupTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DoubleStarredGroupTestCase >> fixtureCheckCount [

	^ 36

]

{ #category : 'Grail-Fixture' }
DoubleStarredGroupTestCase >> fixtureModuleName [

	^ 'double_starred_group'

]

{ #category : 'Grail-Fixture' }
DoubleStarredGroupTestCase >> fixturePath [

	^ 'tests/python/double_starred_group.py'

]
