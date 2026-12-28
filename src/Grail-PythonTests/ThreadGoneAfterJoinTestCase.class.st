"A thread that join() has returned for is gone from sys._current_exceptions
and sys._current_frames, as in CPython, which deletes a thread's state before
join() can return.  threading's Thread._bootstrap released _done while the
thread was still in _thread's live table, and a release that yields once the
slice is spent let the joining thread's join() return with the worker still
listed (CI run 52182003836, HandledExceptionIsPerThreadTestCase).  It now
calls _thread._unlist_thread first.

The test loads tests/python/thread_gone_after_join.py and compares every check
with CPython's answer."
Class {
	#name : 'ThreadGoneAfterJoinTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ThreadGoneAfterJoinTestCase >> fixtureCheckCount [

	^ 4

]

{ #category : 'Grail-Fixture' }
ThreadGoneAfterJoinTestCase >> fixtureModuleName [

	^ 'thread_gone_after_join'

]

{ #category : 'Grail-Fixture' }
ThreadGoneAfterJoinTestCase >> fixturePath [

	^ 'tests/python/thread_gone_after_join.py'

]
