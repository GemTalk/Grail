"A method's call of a function of its own module is a direct send to the
module, as a module-level def's is (#3551), and still sees every rebinding,
deletion and shadow a read of the name would.

The test loads tests/python/method_calls_a_module_function.py and compares
every check with CPython's answer."
Class {
	#name : 'MethodCallsAModuleFunctionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MethodCallsAModuleFunctionTestCase >> fixtureCheckCount [

	^ 32

]

{ #category : 'Grail-Fixture' }
MethodCallsAModuleFunctionTestCase >> fixtureModuleName [

	^ 'method_calls_a_module_function'

]

{ #category : 'Grail-Fixture' }
MethodCallsAModuleFunctionTestCase >> fixturePath [

	^ 'tests/python/method_calls_a_module_function.py'

]
