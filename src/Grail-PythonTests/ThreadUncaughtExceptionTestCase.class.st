"An exception that leaves a thread started by ``_thread.start_new_thread''
ends only that thread, as in CPython's thread_run: a SystemExit, which is what
``_thread.exit()'' raises, quietly, and any other through sys.unraisablehook,
``Exception ignored in thread started by <function>''.  Grail had no
``_thread.exit'', and its thread handler named only Error, so a Python
exception took the whole gem down (_thread class >> _spawnProcess:args:).

The test loads tests/python/thread_uncaught_exception.py and compares every
check with CPython's answer."
Class {
	#name : 'ThreadUncaughtExceptionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ThreadUncaughtExceptionTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
ThreadUncaughtExceptionTestCase >> fixtureModuleName [

	^ 'thread_uncaught_exception'

]

{ #category : 'Grail-Fixture' }
ThreadUncaughtExceptionTestCase >> fixturePath [

	^ 'tests/python/thread_uncaught_exception.py'

]

{ #category : 'Grail-Fixture' }
ThreadUncaughtExceptionTestCase >> fixtureResultsName [

	^ #'r'

]
