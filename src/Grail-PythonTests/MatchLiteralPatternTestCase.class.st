"A literal in a case pattern, or a mapping pattern's literal key, is read
as CPython's literal_expr reads it: a NUMBER or a minus and a NUMBER, a
complex number made of one NUMBER on each side of the operator, strings,
or None, True or False -- token by token, with the real and imaginary
checks raised at the NUMBER that fails, and anything else plain invalid
syntax at the token the rule could not take.  Grail parsed a whole
bitwise-xor expression there, so ``case 1 + (2j):'' and ``case -(1):''
compiled, other errors were the wrong ones over the wrong span, and a
bracket never closed after a literal was reported as the bracket (#3352).

The test loads tests/python/match_literal_pattern.py and compares every
check with CPython's answer."
Class {
	#name : 'MatchLiteralPatternTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MatchLiteralPatternTestCase >> fixtureCheckCount [

	^ 67

]

{ #category : 'Grail-Fixture' }
MatchLiteralPatternTestCase >> fixtureModuleName [

	^ 'match_literal_pattern'

]

{ #category : 'Grail-Fixture' }
MatchLiteralPatternTestCase >> fixturePath [

	^ 'tests/python/match_literal_pattern.py'

]
