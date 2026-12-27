"threading hands out _thread's own primitives, as CPython's threading does:
threading.get_ident is _thread.get_ident (an equal copy once threading is
deployed, #3033).  Each used to be a module-level
function that ran ``import _thread'' on every call, so threading.get_ident()
cost 8 us against 0.9 for _thread.get_ident(), and a threading.RLock acquire
and release, which ask for the ident twice, cost 51 us (#3378).

The test loads tests/python/threading_thread_primitives.py and compares every
check with CPython's answer: that the binding is _thread's function, and that
what is built on the primitives still behaves (idents inside threads, RLock
ownership and re-entry, Condition)."
Class {
	#name : 'ThreadingThreadPrimitivesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ThreadingThreadPrimitivesTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
ThreadingThreadPrimitivesTestCase >> fixtureModuleName [

	^ 'threading_thread_primitives'

]

{ #category : 'Grail-Fixture' }
ThreadingThreadPrimitivesTestCase >> fixturePath [

	^ 'tests/python/threading_thread_primitives.py'

]
