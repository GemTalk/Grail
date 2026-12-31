"globals() inside exec() or eval() into a module's __dict__ is that very dict,
and live, as in CPython (#2767): it is a view of the scope the source runs in, or
the source reads it as it runs (builtins >> ___execScopeFor___:).  Also pins
f.__globals__ for a function such an exec made, which raised
MessageNotUnderstood.

The test loads tests/python/exec_module_globals.py and compares every check
with CPython's answer."
Class {
	#name : 'ExecModuleGlobalsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecModuleGlobalsTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
ExecModuleGlobalsTestCase >> fixtureModuleName [

	^ 'exec_module_globals'

]

{ #category : 'Grail-Fixture' }
ExecModuleGlobalsTestCase >> fixturePath [

	^ 'tests/python/exec_module_globals.py'

]
