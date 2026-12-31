"
An exception caught and re-raised on its way out gets, at each except clause,
the frames it has left since the one before: also in a recursive function and in
nested generators (#3657), and without walking the others again (#3659;
BaseException >> ___growTraceback___:pos:).

The test loads tests/python/traceback_grows_outward.py and compares every check
with CPython's answer.
"
Class {
	#name : 'TracebackGrowsOutwardTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TracebackGrowsOutwardTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
TracebackGrowsOutwardTestCase >> fixtureModuleName [

	^ 'traceback_grows_outward'

]

{ #category : 'Grail-Fixture' }
TracebackGrowsOutwardTestCase >> fixturePath [

	^ 'tests/python/traceback_grows_outward.py'

]
