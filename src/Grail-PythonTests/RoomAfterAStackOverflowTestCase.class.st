"An except clause that takes a RecursionError runs when the frames of the
recursion are gone (BaseException class >> ___atItsTry___:).  It ran on top of
them, in the few hundred frames a stack overflow leaves, so a second runaway
recursion in the clause ended the session, and so did formatting the traceback
(#1261).

The test loads tests/python/room_after_a_stack_overflow.py and compares every
check with CPython's answer."
Class {
	#name : 'RoomAfterAStackOverflowTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RoomAfterAStackOverflowTestCase >> fixtureCheckCount [

	^ 18

]

{ #category : 'Grail-Fixture' }
RoomAfterAStackOverflowTestCase >> fixtureModuleName [

	^ 'room_after_a_stack_overflow'

]

{ #category : 'Grail-Fixture' }
RoomAfterAStackOverflowTestCase >> fixturePath [

	^ 'tests/python/room_after_a_stack_overflow.py'

]

{ #category : 'Grail-Fixture' }
RoomAfterAStackOverflowTestCase >> fixtureResultsName [

	^ #'r'

]
