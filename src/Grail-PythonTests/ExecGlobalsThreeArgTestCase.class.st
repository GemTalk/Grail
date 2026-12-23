"globals() inside exec(src, g, l) is g itself, as in CPython.  It was a copy
of g made when the call began and never written back, so an inner
exec(src, globals()) bound into the copy and neither g nor the outer source
saw the binding (#3007).

The test loads tests/python/exec_globals_three_arg.py and compares every
check with CPython's answer."
Class {
	#name : 'ExecGlobalsThreeArgTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecGlobalsThreeArgTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
ExecGlobalsThreeArgTestCase >> fixtureModuleName [

	^ 'exec_globals_three_arg'

]

{ #category : 'Grail-Fixture' }
ExecGlobalsThreeArgTestCase >> fixturePath [

	^ 'tests/python/exec_globals_three_arg.py'

]
