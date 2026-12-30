"At a string that opens an expression, CPython's error pass first reads what
follows it with the error rules off, and remembers what it read.  So an error
in those tokens is plain invalid syntax: ``f('s' [b c])'' is not a missing
comma (#3604).  Grail named the error.

The test loads tests/python/string_rule_hides_errors.py and compares every
check with CPython's answer."
Class {
	#name : 'StringRuleHidesErrorsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StringRuleHidesErrorsTestCase >> fixtureCheckCount [

	^ 79

]

{ #category : 'Grail-Fixture' }
StringRuleHidesErrorsTestCase >> fixtureModuleName [

	^ 'string_rule_hides_errors'

]

{ #category : 'Grail-Fixture' }
StringRuleHidesErrorsTestCase >> fixturePath [

	^ 'tests/python/string_rule_hides_errors.py'

]
