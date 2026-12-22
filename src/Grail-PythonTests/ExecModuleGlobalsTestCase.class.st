"globals() inside exec() or eval() into a module's __dict__ is that very dict,
and live, as in CPython (#2767).  The source runs in a doit scope seeded from
the module, and the module's __dict__ views that scope while it runs
(builtins >> ___lendModuleDict___:to:), so globals() can answer it.  Also
pins f.__globals__ for a function such an exec made, which raised
MessageNotUnderstood (builtins >> ___doitGlobalsCurrent___:).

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
