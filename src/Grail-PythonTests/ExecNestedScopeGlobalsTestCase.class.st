"
A def, lambda, generator expression or class body in source that exec() or
eval() runs does not see separate locals (#3617, #3636).

The test loads tests/python/exec_nested_scope_globals.py and compares every
check with CPython's answer.
"
Class {
	#name : 'ExecNestedScopeGlobalsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecNestedScopeGlobalsTestCase >> fixtureCheckCount [

	^ 109

]

{ #category : 'Grail-Fixture' }
ExecNestedScopeGlobalsTestCase >> fixtureModuleName [

	^ 'exec_nested_scope_globals'

]

{ #category : 'Grail-Fixture' }
ExecNestedScopeGlobalsTestCase >> fixturePath [

	^ 'tests/python/exec_nested_scope_globals.py'

]
