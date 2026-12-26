"A str holding a lone surrogate reaches sys.stderr, whose error handler is
backslashreplace as in CPython, and an exception whose message holds one has a
str() and a traceback (#2976).  stdout stays strict: a write of such a str
raises UnicodeEncodeError, as CPython's does under a UTF-8 locale.

The test loads tests/python/stderr_surrogate.py and compares every check with
CPython's answer."
Class {
	#name : 'StderrSurrogateTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StderrSurrogateTestCase >> fixtureCheckCount [

	^ 35

]

{ #category : 'Grail-Fixture' }
StderrSurrogateTestCase >> fixtureModuleName [

	^ 'stderr_surrogate'

]

{ #category : 'Grail-Fixture' }
StderrSurrogateTestCase >> fixturePath [

	^ 'tests/python/stderr_surrogate.py'

]
