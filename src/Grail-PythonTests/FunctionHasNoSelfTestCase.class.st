"A Python function has no __self__ and no __func__, a builtin has __self__
but no __func__, and a bound method has both, as in CPython (#2635).
pydoc strips the first parameter from a text signature only when __self__
is set, and Django's Signal.connect takes a receiver with both for a bound
method.

The test loads tests/python/function_has_no_self.py and compares every
check with CPython's answer."
Class {
	#name : 'FunctionHasNoSelfTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FunctionHasNoSelfTestCase >> fixtureCheckCount [

	^ 93

]

{ #category : 'Grail-Fixture' }
FunctionHasNoSelfTestCase >> fixtureModuleName [

	^ 'function_has_no_self'

]

{ #category : 'Grail-Fixture' }
FunctionHasNoSelfTestCase >> fixturePath [

	^ 'tests/python/function_has_no_self.py'

]
