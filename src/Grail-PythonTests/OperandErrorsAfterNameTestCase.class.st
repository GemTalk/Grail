"CPython's error pass reads whatever follows a name as the operand of a
Python 2 statement, with its error rules on, so an error in that operand is
the one it reports: ``foo a if x'' is ``expected 'else' after 'if'
expression'' (#3474), and ``f(match a b)'' the missing comma between a and b
(#3536).  Grail said plain invalid syntax at the operand's first token.

The test loads tests/python/operand_errors_after_name.py and compares every
check with CPython's answer."
Class {
	#name : 'OperandErrorsAfterNameTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OperandErrorsAfterNameTestCase >> fixtureCheckCount [

	^ 77

]

{ #category : 'Grail-Fixture' }
OperandErrorsAfterNameTestCase >> fixtureModuleName [

	^ 'operand_errors_after_name'

]

{ #category : 'Grail-Fixture' }
OperandErrorsAfterNameTestCase >> fixturePath [

	^ 'tests/python/operand_errors_after_name.py'

]
