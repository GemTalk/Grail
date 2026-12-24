"Code exec() or eval() compiles from a plain string is named '<string>', as
CPython names it: co_filename, traceback frames and inspect.getsourcefile.
Grail named it '<grail>', its marker for code with no file at all (#3163).
A string compile() was given a name for keeps that name.

The test loads tests/python/exec_string_filename.py and compares every check
with CPython's answer."
Class {
	#name : 'ExecStringFilenameTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecStringFilenameTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
ExecStringFilenameTestCase >> fixtureModuleName [

	^ 'exec_string_filename'

]

{ #category : 'Grail-Fixture' }
ExecStringFilenameTestCase >> fixturePath [

	^ 'tests/python/exec_string_filename.py'

]
