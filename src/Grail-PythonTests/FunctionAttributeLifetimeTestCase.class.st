"
An attribute on a nested function or a lambda does not keep the function alive
(#3614).

ExecBlockAttrs keeps what Python stores on a function in session tables keyed by
its block.  They held the block strongly, so a function with one attribute --
every functools.wraps wrapper -- lived until the session ended, with everything
its closure and its attributes reach.

The test loads tests/python/function_attribute_lifetime.py and compares every
check with CPython's answer.
"
Class {
	#name : 'FunctionAttributeLifetimeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FunctionAttributeLifetimeTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
FunctionAttributeLifetimeTestCase >> fixtureModuleName [

	^ 'function_attribute_lifetime'

]

{ #category : 'Grail-Fixture' }
FunctionAttributeLifetimeTestCase >> fixturePath [

	^ 'tests/python/function_attribute_lifetime.py'

]
