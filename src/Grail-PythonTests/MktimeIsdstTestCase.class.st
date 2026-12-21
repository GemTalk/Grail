"time.mktime reads tm_isdst as the C library's mktime does (#2907): 0 or 1
chooses between the two instants of the hour the clocks go back, and reads
the fields of the skipped hour, or of a date in the other season, with that
kind of time's offset; mktime(localtime(t)) is t in the repeated hour.

The test loads tests/python/mktime_isdst.py and compares every check with
CPython's answer."
Class {
	#name : 'MktimeIsdstTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MktimeIsdstTestCase >> fixtureCheckCount [

	^ 24

]

{ #category : 'Grail-Fixture' }
MktimeIsdstTestCase >> fixtureModuleName [

	^ 'mktime_isdst'

]

{ #category : 'Grail-Fixture' }
MktimeIsdstTestCase >> fixturePath [

	^ 'tests/python/mktime_isdst.py'

]
