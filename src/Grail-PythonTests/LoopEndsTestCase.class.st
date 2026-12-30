"
A loop finds the end of a native iterator without a StopIteration, whose signal
captures the whole call stack (#3644, #3600; Object >> ___nextOrDrained___).

The test loads tests/python/loop_ends.py and compares every check with
CPython's answer.
"
Class {
	#name : 'LoopEndsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
LoopEndsTestCase >> fixtureCheckCount [

	^ 87

]

{ #category : 'Grail-Fixture' }
LoopEndsTestCase >> fixtureModuleName [

	^ 'loop_ends'

]

{ #category : 'Grail-Fixture' }
LoopEndsTestCase >> fixturePath [

	^ 'tests/python/loop_ends.py'

]
