"No expression error rule applies inside a case pattern, which CPython
parses as patterns in both passes and never as an expression.  Grail read
the ``['' after ``case'' as a subscript, so a parse that failed on the line
of a bracket never closed was reported as the bracket (``case [1 ('', #3342);
took a mapping pattern's value and a keyword pattern for places an
expression is due (``case {1: pass''); and explained a string interrupted
by an expression in a literal pattern (``case ['a' y 'b']:'') as
invalid_expression does.

The test loads tests/python/case_pattern_expression_rules.py and compares
every check with CPython's answer."
Class {
	#name : 'CasePatternExpressionRulesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CasePatternExpressionRulesTestCase >> fixtureCheckCount [

	^ 69

]

{ #category : 'Grail-Fixture' }
CasePatternExpressionRulesTestCase >> fixtureModuleName [

	^ 'case_pattern_expression_rules'

]

{ #category : 'Grail-Fixture' }
CasePatternExpressionRulesTestCase >> fixturePath [

	^ 'tests/python/case_pattern_expression_rules.py'

]
