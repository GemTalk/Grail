"A generator expression that is a call's only argument spans the call's
parentheses, from the ``('' to the ``)'', as CPython's AST node does.  Grail
gave it the position of its clauses' last token (#2950).

The test loads tests/python/genexp_call_position.py and compares every check
with CPython's answer."
Class {
	#name : 'GenexpCallPositionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GenexpCallPositionTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
GenexpCallPositionTestCase >> fixtureModuleName [

	^ 'genexp_call_position'

]

{ #category : 'Grail-Fixture' }
GenexpCallPositionTestCase >> fixturePath [

	^ 'tests/python/genexp_call_position.py'

]
