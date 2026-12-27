"threading's Lock and RLock are _thread's, as in CPython 3.13 and later:
threading.Lock is _thread.LockType (it was a function, so isinstance raised),
and threading.RLock() answers _thread.RLock, which now has the private
methods Condition uses (_is_owned, _release_save, _acquire_restore,
_recursion_count).  The pure-Python RLock it replaces cost 22 us per acquire
and release against 2 for _thread's (#3390).

The test loads tests/python/thread_lock_types.py and compares every check
with CPython's answer: the names and reprs of both types, the private
methods, Condition over the default RLock, and an RLock taken in a generator
body being held by the thread running it."
Class {
	#name : 'ThreadLockTypesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ThreadLockTypesTestCase >> fixtureCheckCount [

	^ 22

]

{ #category : 'Grail-Fixture' }
ThreadLockTypesTestCase >> fixtureModuleName [

	^ 'thread_lock_types'

]

{ #category : 'Grail-Fixture' }
ThreadLockTypesTestCase >> fixturePath [

	^ 'tests/python/thread_lock_types.py'

]
