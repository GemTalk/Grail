"
f_locals of a frame sys._getframe() answered, read late (#3276).
"
Class {
	#name : 'FrameLocalsReadLateTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FrameLocalsReadLateTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
FrameLocalsReadLateTestCase >> fixtureModuleName [

	^ 'frame_locals_read_late'

]

{ #category : 'Grail-Fixture' }
FrameLocalsReadLateTestCase >> fixturePath [

	^ 'tests/python/frame_locals_read_late.py'

]

{ #category : 'Grail-Fixture' }
FrameLocalsReadLateTestCase >> fixtureResultsName [

	^ #'r'

]
