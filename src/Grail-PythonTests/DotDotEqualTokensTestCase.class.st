"Python has no ``..='' operator: CPython's lexer reads a dot, a dot and an
``='', so an error in ``x = b..=1'' is placed on the second dot.  Grail's
tokenizer took ``..='' as one operator, by the rule that makes ``**='' and
``//='', so its errors covered all three characters from the first dot
(#3519).

The test loads tests/python/dot_dot_equal_tokens.py and compares every check
with CPython's answer."
Class {
	#name : 'DotDotEqualTokensTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DotDotEqualTokensTestCase >> fixtureCheckCount [

	^ 29

]

{ #category : 'Grail-Fixture' }
DotDotEqualTokensTestCase >> fixtureModuleName [

	^ 'dot_dot_equal_tokens'

]

{ #category : 'Grail-Fixture' }
DotDotEqualTokensTestCase >> fixturePath [

	^ 'tests/python/dot_dot_equal_tokens.py'

]
