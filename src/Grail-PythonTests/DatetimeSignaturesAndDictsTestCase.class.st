"datetime's date, datetime, time, timedelta, tzinfo and timezone as inspect,
pydoc and copy see them, as in CPython (#3196): their methods' signatures
are CPython's text signatures, or none; their class dicts list no name
CPython's do not; replace() takes its fields positionally and rejects the
arguments CPython's rejects; and date, time and datetime have __replace__.

The test loads tests/python/datetime_signatures_and_dicts.py and compares
every check with CPython's answer."
Class {
	#name : 'DatetimeSignaturesAndDictsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DatetimeSignaturesAndDictsTestCase >> fixtureCheckCount [

	^ 70

]

{ #category : 'Grail-Fixture' }
DatetimeSignaturesAndDictsTestCase >> fixtureModuleName [

	^ 'datetime_signatures_and_dicts'

]

{ #category : 'Grail-Fixture' }
DatetimeSignaturesAndDictsTestCase >> fixturePath [

	^ 'tests/python/datetime_signatures_and_dicts.py'

]
