"
threading.local keeps one thread's values from every other thread, runs a
subclass's __init__ in each thread, and lets go of a thread's values when the
thread ends or the local dies (#3874).

The test loads tests/python/thread_local.py and compares every check with
CPython's answer.
"
Class {
	#name : 'ThreadLocalTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ThreadLocalTestCase >> fixtureCheckCount [

	^ 51

]

{ #category : 'Grail-Fixture' }
ThreadLocalTestCase >> fixtureModuleName [

	^ 'thread_local'

]

{ #category : 'Grail-Fixture' }
ThreadLocalTestCase >> fixturePath [

	^ 'tests/python/thread_local.py'

]
