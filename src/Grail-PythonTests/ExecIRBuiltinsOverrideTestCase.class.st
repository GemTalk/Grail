"
Code exec'd with its own ``__builtins__'' reads those builtins on the IR path
too (plan P5.2, decision D2): a doit under an override runs through IR with
every builtin fast path off, as its text does, so ``len'', ``print'',
``__import__'' and ``super'' are read from the mapping when the code runs.

The test loads tests/python/exec_ir_builtins_override.py and compares every
check with CPython's answer; on the IR arm it also checks, from importlib
___irStats___, that those doits ran through IR rather than the text.
"
Class {
	#name : 'ExecIRBuiltinsOverrideTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecIRBuiltinsOverrideTestCase >> fixtureCheckCount [

	^ 27

]

{ #category : 'Grail-Fixture' }
ExecIRBuiltinsOverrideTestCase >> fixtureModuleName [

	^ 'exec_ir_builtins_override'

]

{ #category : 'Grail-Fixture' }
ExecIRBuiltinsOverrideTestCase >> fixturePath [

	^ 'tests/python/exec_ir_builtins_override.py'

]

{ #category : 'Grail-Tests' }
ExecIRBuiltinsOverrideTestCase >> testTheOverriddenDoitsRunThroughIR [
	"On the IR arm none of the fixture's doits goes to the text for its
	override: each one is built (``built'' in ___irStats___'s #doit) and
	none is counted under a builtins reason."

	| doits |
	importlib ___irCodegenEnabled___ ifFalse: [^ self].
	self ___forget___.
	importlib ___irStatsReset___.
	importlib
		loadModuleFromPath: importlib grailDir , '/' , self fixturePath
		name: self fixtureModuleName.
	doits := importlib ___irStats___ at: #doit.
	self assert: (doits at: 'built' otherwise: 0) >= 25.
	self assert: (doits keys select: [:k | (k asString indexOfSubCollection: 'uiltins') > 0]) isEmpty
		description: doits printString

]

