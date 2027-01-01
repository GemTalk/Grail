"
Tests for the traceback of an exception raised deep in a recursion (issue
#3902), in tests/python/deep_traceback.py.

Past slot 2033 of a captured stack the VM puts an object in a method's place
that is not identical to it, so the walk dropped or misnamed every frame there
that has a block (BaseException class >> ___captureOf___:).
"
Class {
	#name : 'DeepTracebackTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DeepTracebackTestCase >> fixtureCheckCount [

	^ 25

]

{ #category : 'Grail-Fixture' }
DeepTracebackTestCase >> fixtureModuleName [

	^ 'deep_traceback'

]

{ #category : 'Grail-Fixture' }
DeepTracebackTestCase >> fixturePath [

	^ 'tests/python/deep_traceback.py'

]

{ #category : 'Grail-Fixture' }
DeepTracebackTestCase >> fixtureResultsName [

	^ #'r'

]
