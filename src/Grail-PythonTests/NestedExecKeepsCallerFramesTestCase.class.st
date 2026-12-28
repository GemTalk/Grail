"A traceback through an exec() nested in another exec() or eval() keeps the
frame that called the outer one, and every frame above it (#3044).  exec()'s
handler passes the exception on, and the Python except then runs from
_executeOuterHandler:, which the catcher lookup did not read.  It took exec's
own on:do: for the catcher, and the walk stopped at the next ``<module>''.

Also a try/finally in exec'd code and an exec in a generator, whose re-raise
comes after the raising frames have unwound.

The test loads tests/python/nested_exec_keeps_caller_frames.py and compares
every check with CPython's answer."
Class {
	#name : 'NestedExecKeepsCallerFramesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NestedExecKeepsCallerFramesTestCase >> fixtureCheckCount [

	^ 26

]

{ #category : 'Grail-Fixture' }
NestedExecKeepsCallerFramesTestCase >> fixtureModuleName [

	^ 'nested_exec_keeps_caller_frames'

]

{ #category : 'Grail-Fixture' }
NestedExecKeepsCallerFramesTestCase >> fixturePath [

	^ 'tests/python/nested_exec_keeps_caller_frames.py'

]
