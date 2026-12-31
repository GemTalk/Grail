"A list or set whose items are followed by a comma and a comprehension's
clauses, ``[b, for x in y]'', is told that the target needs parentheses, once
the clauses parse, as CPython does (#3517, #3345).

The test loads tests/python/comprehension_target_needs_parentheses.py and
compares every check with CPython's answer."
Class {
	#name : 'ComprehensionTargetHintTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ComprehensionTargetHintTestCase >> fixtureCheckCount [

	^ 49

]

{ #category : 'Grail-Fixture' }
ComprehensionTargetHintTestCase >> fixtureModuleName [

	^ 'comprehension_target_needs_parentheses'

]

{ #category : 'Grail-Fixture' }
ComprehensionTargetHintTestCase >> fixturePath [

	^ 'tests/python/comprehension_target_needs_parentheses.py'

]
