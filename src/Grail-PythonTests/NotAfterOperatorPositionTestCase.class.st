"A ``not'' after an arithmetic operator, reported where CPython reports it.
When no prefix of its operand parses -- ``f(a + not)'', ``- not -'' -- it is
invalid syntax at the ``not'', where Grail reported the token after it
(#3218).  When a prefix parses and the operand runs on into something that
does not, ``'not' after an operator must be parenthesized'' covers the
``not'' and that prefix: ``a + not x[]'' over ``not x''.

The test loads tests/python/not_after_operator_position.py and compares every
check with CPython's answer."
Class {
	#name : 'NotAfterOperatorPositionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NotAfterOperatorPositionTestCase >> fixtureCheckCount [

	^ 115

]

{ #category : 'Grail-Fixture' }
NotAfterOperatorPositionTestCase >> fixtureModuleName [

	^ 'not_after_operator_position'

]

{ #category : 'Grail-Fixture' }
NotAfterOperatorPositionTestCase >> fixturePath [

	^ 'tests/python/not_after_operator_position.py'

]
