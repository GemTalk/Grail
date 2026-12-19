"A subscript's tuple of indices -- ``x[a, b]'', ``x[*b]'' -- starts at its
first index, as CPython's slices rule spans it (PythonParser >>
parseSubscript); it was located from its last.

The test loads tests/python/ast_subscript_tuple_location.py and compares
every check with CPython's answer."
Class {
	#name : 'AstSubscriptTupleLocationTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AstSubscriptTupleLocationTestCase >> fixtureCheckCount [

	^ 23

]

{ #category : 'Grail-Fixture' }
AstSubscriptTupleLocationTestCase >> fixtureModuleName [

	^ 'ast_subscript_tuple_location'

]

{ #category : 'Grail-Fixture' }
AstSubscriptTupleLocationTestCase >> fixturePath [

	^ 'tests/python/ast_subscript_tuple_location.py'

]
