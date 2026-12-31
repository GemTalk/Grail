"
An exception that a finally clause interrupts has a traceback, out to the
function the clause is in (#3698; BaseException >> ___tracebackToFinally___).

The test loads tests/python/interrupted_exception_traceback.py and compares
every check with CPython's answer.
"
Class {
	#name : 'InterruptedExceptionTracebackTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
InterruptedExceptionTracebackTestCase >> fixtureCheckCount [

	^ 17

]

{ #category : 'Grail-Fixture' }
InterruptedExceptionTracebackTestCase >> fixtureModuleName [

	^ 'interrupted_exception_traceback'

]

{ #category : 'Grail-Fixture' }
InterruptedExceptionTracebackTestCase >> fixturePath [

	^ 'tests/python/interrupted_exception_traceback.py'

]
