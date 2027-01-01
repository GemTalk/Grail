"
A function that came from another module goes on meaning what Python means by it
after Grail has remembered what its calls came to (#3999; PyKnownCall).

The test loads tests/python/function_handle_calls.py and compares every check
with CPython's answer.
"
Class {
	#name : 'FunctionHandleCallsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FunctionHandleCallsTestCase >> fixtureCheckCount [

	^ 16

]

{ #category : 'Grail-Fixture' }
FunctionHandleCallsTestCase >> fixtureModuleName [

	^ 'function_handle_calls'

]

{ #category : 'Grail-Fixture' }
FunctionHandleCallsTestCase >> fixturePath [

	^ 'tests/python/function_handle_calls.py'

]
