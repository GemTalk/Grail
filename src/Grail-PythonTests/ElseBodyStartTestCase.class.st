"A conditional with no ``else'' is ``expected 'else' after 'if' expression'',
reported from its body to its condition.  The range starts where the body's
node starts, as CPython's RAISE_SYNTAX_ERROR_KNOWN_RANGE does: parentheses
around an expression are not part of its node, so ``(a) if x'' starts at the
``a'', while a tuple or ``(a).b'' starts at the parenthesis.  Grail started it
at the conditional's first token, the opening parenthesis (#3477).  Where
the condition is cut short (``a if (b) + else c''), the range ends where the
longest prefix that parses ends, inside its parentheses, and Grail ended it at
the prefix's last token.

The test loads tests/python/else_body_start.py and compares every check with
CPython's answer."
Class {
	#name : 'ElseBodyStartTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ElseBodyStartTestCase >> fixtureCheckCount [

	^ 36

]

{ #category : 'Grail-Fixture' }
ElseBodyStartTestCase >> fixtureModuleName [

	^ 'else_body_start'

]

{ #category : 'Grail-Fixture' }
ElseBodyStartTestCase >> fixturePath [

	^ 'tests/python/else_body_start.py'

]
