"exec('del x', globals()) takes a module global out, as CPython does.
Reflecting the deletion back into a module's dict sent it a Smalltalk-only
selector, and the MessageNotUnderstood stopped the program, past every
``except''; behind it, ``global x; del x'' in the exec'd source raised
KeyError (#2378).

The test loads tests/python/exec_del_module_globals.py and compares every
check with CPython's answer."
Class {
	#name : 'ExecDelModuleGlobalsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecDelModuleGlobalsTestCase >> fixtureCheckCount [

	^ 16

]

{ #category : 'Grail-Fixture' }
ExecDelModuleGlobalsTestCase >> fixtureModuleName [

	^ 'exec_del_module_globals'

]

{ #category : 'Grail-Fixture' }
ExecDelModuleGlobalsTestCase >> fixturePath [

	^ 'tests/python/exec_del_module_globals.py'

]
