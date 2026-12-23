"zoneinfo is CPython 3.14.8's, and reads the system's tz database through
sysconfig's TZPATH as CPython does.  It replaced a UTC-only stub whose
ZoneInfo was not a tzinfo, so no datetime could hold one.

The test loads tests/python/zoneinfo_reads_the_tz_database.py and compares
every check with CPython's answer."
Class {
	#name : 'ZoneinfoReadsTheTzDatabaseTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ZoneinfoReadsTheTzDatabaseTestCase >> fixtureCheckCount [

	^ 16

]

{ #category : 'Grail-Fixture' }
ZoneinfoReadsTheTzDatabaseTestCase >> fixtureModuleName [

	^ 'zoneinfo_reads_the_tz_database'

]

{ #category : 'Grail-Fixture' }
ZoneinfoReadsTheTzDatabaseTestCase >> fixturePath [

	^ 'tests/python/zoneinfo_reads_the_tz_database.py'

]

{ #category : 'Grail-Fixture' }
ZoneinfoReadsTheTzDatabaseTestCase >> fixtureResultsName [

	^ #'r'

]
