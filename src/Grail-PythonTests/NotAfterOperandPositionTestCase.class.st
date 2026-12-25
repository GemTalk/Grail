"A bare ``not'' after an operand is invalid syntax at the token after it, as
CPython reports it: its generic error lands on the furthest token its first
pass read, and notin_bitwise_or read past the ``not'' looking for ``in''.
Grail reported the ``not'' (#3213).  Where CPython's first pass reads no
comparison -- a del, for or ``as'' target, an import, a parameter -- the
error stays at the ``not''.

The test loads tests/python/not_after_operand_position.py and compares every
check with CPython's answer."
Class {
	#name : 'NotAfterOperandPositionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NotAfterOperandPositionTestCase >> fixtureCheckCount [

	^ 81

]

{ #category : 'Grail-Fixture' }
NotAfterOperandPositionTestCase >> fixtureModuleName [

	^ 'not_after_operand_position'

]

{ #category : 'Grail-Fixture' }
NotAfterOperandPositionTestCase >> fixturePath [

	^ 'tests/python/not_after_operand_position.py'

]
