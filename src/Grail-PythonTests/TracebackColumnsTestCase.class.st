"
Compares the columns of traceback frames with CPython's, for errors in a
generator's frame, an unpacking's target, del of a name and star arguments.
"
Class {
	#name : 'TracebackColumnsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TracebackColumnsTestCase >> fixtureCheckCount [

	^ 40

]

{ #category : 'Grail-Fixture' }
TracebackColumnsTestCase >> fixtureModuleName [

	^ 'traceback_columns'

]

{ #category : 'Grail-Fixture' }
TracebackColumnsTestCase >> fixturePath [

	^ 'tests/python/traceback_columns.py'

]

{ #category : 'Grail-Fixture' }
TracebackColumnsTestCase >> fixtureResultsName [

	^ #'r'

]
