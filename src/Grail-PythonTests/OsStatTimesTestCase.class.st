"os.stat and os.utime keep a time's fraction of a second (#3719)."
Class {
	#name : 'OsStatTimesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OsStatTimesTestCase >> fixtureCheckCount [

	^ 31

]

{ #category : 'Grail-Fixture' }
OsStatTimesTestCase >> fixtureModuleName [

	^ 'os_stat_times'

]

{ #category : 'Grail-Fixture' }
OsStatTimesTestCase >> fixturePath [

	^ 'tests/python/os_stat_times.py'

]

{ #category : 'Grail-Fixture' }
OsStatTimesTestCase >> fixtureResultsName [

	^ #'r'

]
