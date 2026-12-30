"A weak reference's callback may be any callable, and what it raises goes to
sys.unraisablehook, not out of gc.collect() (WeakReference class >>
___callBack___:with:).  Only a lambda or a nested function used to be called.

The test loads tests/python/weakref_callbacks.py and compares every check with
CPython's answer."
Class {
	#name : 'WeakrefCallbacksTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
WeakrefCallbacksTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
WeakrefCallbacksTestCase >> fixtureModuleName [

	^ 'weakref_callbacks'

]

{ #category : 'Grail-Fixture' }
WeakrefCallbacksTestCase >> fixturePath [

	^ 'tests/python/weakref_callbacks.py'

]
