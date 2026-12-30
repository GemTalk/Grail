"
A StopIteration that leaves a generator keeps its traceback as the __cause__ of
the RuntimeError that replaces it (#3649; PyGeneratorBase >>
___replaceEscaped___:message:).

The test loads tests/python/stopiteration_cause_traceback.py and compares every
check with CPython's answer.
"
Class {
	#name : 'StopIterationCauseTracebackTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StopIterationCauseTracebackTestCase >> fixtureCheckCount [

	^ 16

]

{ #category : 'Grail-Fixture' }
StopIterationCauseTracebackTestCase >> fixtureModuleName [

	^ 'stopiteration_cause_traceback'

]

{ #category : 'Grail-Fixture' }
StopIterationCauseTracebackTestCase >> fixturePath [

	^ 'tests/python/stopiteration_cause_traceback.py'

]
