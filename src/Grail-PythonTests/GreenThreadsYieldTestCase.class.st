"A thread that spins on time.sleep(0), or on a select() that answers without
waiting, lets a started thread run, as in CPython, which releases the GIL in
both (#2676).  Grail's threads are green and never preempt, so a polling loop
gives the processor away only where it yields; a test_poplib SSL server
handler that was always writable used to hold it for good.  A loop that never
blocks now also yields at a lock release once its thread has had the switch
interval, as CPython switches threads (test_queue's q.get(False) readers).

The test loads tests/python/green_threads_yield.py and compares every check
with CPython's answer."
Class {
	#name : 'GreenThreadsYieldTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GreenThreadsYieldTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
GreenThreadsYieldTestCase >> fixtureModuleName [

	^ 'green_threads_yield'

]

{ #category : 'Grail-Fixture' }
GreenThreadsYieldTestCase >> fixturePath [

	^ 'tests/python/green_threads_yield.py'

]

{ #category : 'Grail-Fixture' }
GreenThreadsYieldTestCase >> fixtureResultsName [

	^ #'r'

]
