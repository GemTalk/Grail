"A function, lambda or method that exec() or eval() makes answers the globals
mapping it was handed as ``__globals__'', the same object, as in CPython 3.14:
for a def, a nested def, a lambda, a method and a def nested in one, a def
under a class-body ``if'', the three-argument form, a dict subclass and one
code object run in two dicts.  get_type_hints resolves string annotations
there, both during the exec and after the caller adds a name.  Functions had
no __globals__ and methods answered the exec's internal scope (#2783).
Reading __globals__ once the exec is over leaves alone what the caller
stored in, replaced or deleted from the dict since (#3150).

The test loads tests/python/exec_function_globals.py and compares every check
with CPython's answer."
Class {
	#name : 'ExecFunctionGlobalsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecFunctionGlobalsTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
ExecFunctionGlobalsTestCase >> fixtureModuleName [

	^ 'exec_function_globals'

]

{ #category : 'Grail-Fixture' }
ExecFunctionGlobalsTestCase >> fixturePath [

	^ 'tests/python/exec_function_globals.py'

]
