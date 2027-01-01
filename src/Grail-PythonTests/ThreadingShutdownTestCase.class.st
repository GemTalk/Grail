"
threading._shutdown() calls its callbacks and waits for the threads that are not
daemons, an executor's workers included (#3851).

The test loads tests/python/threading_shutdown.py and compares every check with
CPython's answer.
"
Class {
	#name : 'ThreadingShutdownTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ThreadingShutdownTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
ThreadingShutdownTestCase >> fixtureModuleName [

	^ 'threading_shutdown'

]

{ #category : 'Grail-Fixture' }
ThreadingShutdownTestCase >> fixturePath [

	^ 'tests/python/threading_shutdown.py'

]
