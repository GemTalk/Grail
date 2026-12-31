"A StackSummary reads a changed file again, counts repeated frames and takes a
negative limit, and TracebackException has print().  Turning on test_traceback's
caret tests found all four.

The test loads tests/python/traceback_stack_summary.py and compares every check
with CPython's answer."
Class {
	#name : 'TracebackStackSummaryTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TracebackStackSummaryTestCase >> fixtureCheckCount [

	^ 33

]

{ #category : 'Grail-Fixture' }
TracebackStackSummaryTestCase >> fixtureModuleName [

	^ 'traceback_stack_summary'

]

{ #category : 'Grail-Fixture' }
TracebackStackSummaryTestCase >> fixturePath [

	^ 'tests/python/traceback_stack_summary.py'

]
