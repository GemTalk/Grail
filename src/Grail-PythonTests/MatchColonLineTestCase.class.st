"A match line that ends without its colon is ``expected ':''' only where
``match'' opens its line, as CPython's invalid_match_stmt has it: the rule is an
alternative of match_stmt, which is not tried after a semicolon or in a
one-line suite, so ``x = 1; match a'' is invalid syntax at the ``a''.  A subject
may end with a comma, so ``match a,'' is a match statement missing its colon.
Grail said ``expected ':''' wherever the line continued with a subject, and
``invalid syntax'' after a trailing comma (#3476).

The test loads tests/python/match_colon_line.py and compares every check with
CPython's answer."
Class {
	#name : 'MatchColonLineTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MatchColonLineTestCase >> fixtureCheckCount [

	^ 43

]

{ #category : 'Grail-Fixture' }
MatchColonLineTestCase >> fixtureModuleName [

	^ 'match_colon_line'

]

{ #category : 'Grail-Fixture' }
MatchColonLineTestCase >> fixturePath [

	^ 'tests/python/match_colon_line.py'

]
