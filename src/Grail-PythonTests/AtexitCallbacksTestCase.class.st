"What atexit does with the callbacks it is given: the order they run in, how a
failing one is reported, which ones unregister() finds, and that two instances
of the module share them.

The test loads tests/python/atexit_callbacks.py and compares every check with
CPython's answer.  That the callbacks run when a program ends is checked by
tests/scripts/test_grail_launcher.sh."
Class {
	#name : 'AtexitCallbacksTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AtexitCallbacksTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
AtexitCallbacksTestCase >> fixtureModuleName [

	^ 'atexit_callbacks'

]

{ #category : 'Grail-Fixture' }
AtexitCallbacksTestCase >> fixturePath [

	^ 'tests/python/atexit_callbacks.py'

]
