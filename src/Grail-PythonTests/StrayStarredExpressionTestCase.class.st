"A starred expression stands only where CPython's grammar names one: a
comprehension's iterable or condition, a dict key, a keyword argument's value,
a parameter's default and the operand of ``not'', ``await'', ``raise'', ... are
invalid syntax at the ``*'', and a lone starred for iterable or yield value is
``can't use starred expression here''.  Grail's parseAtom read a star wherever
an atom may stand, so all of them compiled and failed only when they ran
(#3257, #3269).

The test loads tests/python/stray_starred_expression.py and compares every
check with CPython's answer."
Class {
	#name : 'StrayStarredExpressionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StrayStarredExpressionTestCase >> fixtureCheckCount [

	^ 115

]

{ #category : 'Grail-Fixture' }
StrayStarredExpressionTestCase >> fixtureModuleName [

	^ 'stray_starred_expression'

]

{ #category : 'Grail-Fixture' }
StrayStarredExpressionTestCase >> fixturePath [

	^ 'tests/python/stray_starred_expression.py'

]
