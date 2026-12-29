"Inside brackets, two expressions side by side are ``invalid syntax.
Perhaps you forgot a comma?'', over the two.  CPython's second expression is
a PEG parse, which backs off to the longest prefix that is an expression, so
``f(a b +)'', ``f(a b.)'' and ``f(a.b c (:'' get the hint too.  Grail gave it
only when everything after the first expression parsed whole, and answered
plain ``invalid syntax'' at the second (#3217).

The test loads tests/python/missing_comma_operand_prefix.py and compares
every check with CPython's answer."
Class {
	#name : 'MissingCommaOperandPrefixTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MissingCommaOperandPrefixTestCase >> fixtureCheckCount [

	^ 52

]

{ #category : 'Grail-Fixture' }
MissingCommaOperandPrefixTestCase >> fixtureModuleName [

	^ 'missing_comma_operand_prefix'

]

{ #category : 'Grail-Fixture' }
MissingCommaOperandPrefixTestCase >> fixturePath [

	^ 'tests/python/missing_comma_operand_prefix.py'

]
