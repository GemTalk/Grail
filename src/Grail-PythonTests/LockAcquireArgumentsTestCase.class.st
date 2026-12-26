"_thread's lock and RLock take acquire's blocking and timeout by position or
by name, take blocking by its truth, and raise CPython's errors for bad
arguments.  Both dropped their keywords, so acquire(blocking=False) on a held
lock waited for it, and the RLock ignored a timeout altogether.

The test loads tests/python/lock_acquire_arguments.py and compares every
check with CPython's answer."
Class {
	#name : 'LockAcquireArgumentsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
LockAcquireArgumentsTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
LockAcquireArgumentsTestCase >> fixtureModuleName [

	^ 'lock_acquire_arguments'

]

{ #category : 'Grail-Fixture' }
LockAcquireArgumentsTestCase >> fixturePath [

	^ 'tests/python/lock_acquire_arguments.py'

]
