"inspect's frame records with the source line and columns CPython gives:
code_context and index for every inspect.stack() record, and positions, a
dis.Positions, for the call a frame is making or the expression a traceback
entry raised at.  test_inspect's TestInterpreterStack.test_stack and
test_trace.

The test loads tests/python/frameinfo_positions.py and compares every
check with CPython's answer."
Class {
	#name : 'FrameInfoPositionsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FrameInfoPositionsTestCase >> fixtureCheckCount [

	^ 20

]

{ #category : 'Grail-Fixture' }
FrameInfoPositionsTestCase >> fixtureModuleName [

	^ 'frameinfo_positions'

]

{ #category : 'Grail-Fixture' }
FrameInfoPositionsTestCase >> fixturePath [

	^ 'tests/python/frameinfo_positions.py'

]

{ #category : 'Grail-Fixture' }
FrameInfoPositionsTestCase >> fixtureResultsName [

	^ #'r'

]
