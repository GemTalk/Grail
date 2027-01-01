"
A nested function's defaults do not keep its enclosing frame alive (#3975;
FunctionDefAst >> ___emitDefaultValuesOn___:).

The test loads tests/python/function_default_holds_no_frame.py and compares
every check with CPython's answer.
"
Class {
	#name : 'FunctionDefaultHoldsNoFrameTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FunctionDefaultHoldsNoFrameTestCase >> fixtureCheckCount [

	^ 24

]

{ #category : 'Grail-Fixture' }
FunctionDefaultHoldsNoFrameTestCase >> fixtureModuleName [

	^ 'function_default_holds_no_frame'

]

{ #category : 'Grail-Fixture' }
FunctionDefaultHoldsNoFrameTestCase >> fixturePath [

	^ 'tests/python/function_default_holds_no_frame.py'

]
