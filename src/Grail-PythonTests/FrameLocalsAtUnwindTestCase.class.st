"A frame whose function ended by raising keeps the locals it had at the raise,
as in CPython: a frame taken with sys._getframe() or inspect.currentframe(),
then a variable bound, then a raise caught further out, shows that variable
(test_inspect's TestInterpreterStack.test_frame).  The traceback is built at
the catch, while the raising frames are still on the stack, and each frame a
walk handed out is renewed there: a view already handed out, a caller frame
reached by f_back, every level of a recursion with its own values, a deleted
name gone.

The test loads tests/python/frame_locals_at_unwind.py and compares every check
with CPython's answer."
Class {
	#name : 'FrameLocalsAtUnwindTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FrameLocalsAtUnwindTestCase >> fixtureCheckCount [

	^ 8

]

{ #category : 'Grail-Fixture' }
FrameLocalsAtUnwindTestCase >> fixtureModuleName [

	^ 'frame_locals_at_unwind'

]

{ #category : 'Grail-Fixture' }
FrameLocalsAtUnwindTestCase >> fixturePath [

	^ 'tests/python/frame_locals_at_unwind.py'

]

{ #category : 'Grail-Fixture' }
FrameLocalsAtUnwindTestCase >> fixtureResultsName [

	^ #'r'

]
