"The Python 2 hint, ``Missing parentheses in call to 'print'. Did you mean
print(...)?'', is given wherever an expression can stand, as CPython's
invalid_legacy_expression gives it: in a call's arguments, a display, an
assignment's value, a lambda body, an if test.  Grail gave it only for a
statement that starts with print or exec (#3176).

The test loads tests/python/legacy_call_in_expression.py and compares every
check with CPython's answer."
Class {
	#name : 'LegacyCallInExpressionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
LegacyCallInExpressionTestCase >> fixtureCheckCount [

	^ 74

]

{ #category : 'Grail-Fixture' }
LegacyCallInExpressionTestCase >> fixtureModuleName [

	^ 'legacy_call_in_expression'

]

{ #category : 'Grail-Fixture' }
LegacyCallInExpressionTestCase >> fixturePath [

	^ 'tests/python/legacy_call_in_expression.py'

]
