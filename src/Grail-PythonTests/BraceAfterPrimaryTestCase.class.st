"CPython's error pass reads the first items in the braces right after a
primary, looking for a generator expression, and raises an error it meets in
them: ``a {b c}'' is the missing comma between b and c (#3726).  Grail said
plain invalid syntax at the brace.

The test loads tests/python/brace_after_primary.py and compares every check
with CPython's answer."
Class {
	#name : 'BraceAfterPrimaryTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BraceAfterPrimaryTestCase >> fixtureCheckCount [

	^ 70

]

{ #category : 'Grail-Fixture' }
BraceAfterPrimaryTestCase >> fixtureModuleName [

	^ 'brace_after_primary'

]

{ #category : 'Grail-Fixture' }
BraceAfterPrimaryTestCase >> fixturePath [

	^ 'tests/python/brace_after_primary.py'

]
