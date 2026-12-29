"Inside a bracket, a pass, break or continue right after a token the parse
refused is not read as a statement: CPython's error pass parses no expression
after a token it could not accept, so ``f(x for x in y, (b: pass'' is
``Generator expression must be parenthesized'', not the bracket.  Grail's
expect:value: consumed the refused token before raising, so the reading of
what followed started one token late, at the pass (#3525).

The test loads tests/python/pass_after_refused_token.py and compares every
check with CPython's answer."
Class {
	#name : 'PassAfterRefusedTokenTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PassAfterRefusedTokenTestCase >> fixtureCheckCount [

	^ 21

]

{ #category : 'Grail-Fixture' }
PassAfterRefusedTokenTestCase >> fixtureModuleName [

	^ 'pass_after_refused_token'

]

{ #category : 'Grail-Fixture' }
PassAfterRefusedTokenTestCase >> fixturePath [

	^ 'tests/python/pass_after_refused_token.py'

]
