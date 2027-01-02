"
The fields of a frame and a traceback, read off the type and off an instance,
stored and deleted, are CPython's (#3278).
"
Class {
	#name : 'FrameAndTracebackFieldsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FrameAndTracebackFieldsTestCase >> fixtureCheckCount [

	^ 33

]

{ #category : 'Grail-Fixture' }
FrameAndTracebackFieldsTestCase >> fixtureModuleName [

	^ 'frame_and_traceback_fields'

]

{ #category : 'Grail-Fixture' }
FrameAndTracebackFieldsTestCase >> fixturePath [

	^ 'tests/python/frame_and_traceback_fields.py'

]

{ #category : 'Grail-Fixture' }
FrameAndTracebackFieldsTestCase >> fixtureResultsName [

	^ #'r'

]
