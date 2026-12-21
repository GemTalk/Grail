"time.tzset() keeps the rule a POSIX TZ string writes (#2898): the time
module's globals, localtime, mktime and datetime.fromtimestamp follow the
string's own dates in both hemispheres, with quoted names, Julian and
zero-based days and a time of day.

The test loads tests/python/tzset_posix_rules.py and compares every check
with CPython's answer."
Class {
	#name : 'TzsetPosixRulesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TzsetPosixRulesTestCase >> fixtureCheckCount [

	^ 50

]

{ #category : 'Grail-Fixture' }
TzsetPosixRulesTestCase >> fixtureModuleName [

	^ 'tzset_posix_rules'

]

{ #category : 'Grail-Fixture' }
TzsetPosixRulesTestCase >> fixturePath [

	^ 'tests/python/tzset_posix_rules.py'

]
