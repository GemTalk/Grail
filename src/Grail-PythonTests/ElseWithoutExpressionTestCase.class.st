"A conditional whose else is followed by nothing that parses as an expression
is ``expected expression after 'else', but statement is given'', at the token
after the else: ``1 if a else (1 +)'' (#3724).  Grail said plain invalid syntax
where the parse of it stopped.

The test loads tests/python/else_without_expression.py and compares every check
with CPython's answer."
Class {
	#name : 'ElseWithoutExpressionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ElseWithoutExpressionTestCase >> fixtureCheckCount [

	^ 59

]

{ #category : 'Grail-Fixture' }
ElseWithoutExpressionTestCase >> fixtureModuleName [

	^ 'else_without_expression'

]

{ #category : 'Grail-Fixture' }
ElseWithoutExpressionTestCase >> fixturePath [

	^ 'tests/python/else_without_expression.py'

]
