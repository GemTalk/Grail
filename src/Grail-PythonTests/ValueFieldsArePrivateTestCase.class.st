"The fields of a date, time, datetime, timedelta and Struct are out of a
subclass's reach, as CPython's C fields are (#3952), and an object that an
earlier Grail committed, with its fields under _year and the like, still reads.

The test loads tests/python/value_fields_are_private.py and compares every check
with CPython's answer."
Class {
	#name : 'ValueFieldsArePrivateTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
ValueFieldsArePrivateTestCase >> ___of___: aClass fields: names values: values [
	"An instance as an earlier Grail made it."

	| inst |
	inst := aClass new.
	names with: values do: [:name :value | inst dynamicInstVarAt: name put: value].
	^ inst

]

{ #category : 'Grail-Fixture' }
ValueFieldsArePrivateTestCase >> fixtureCheckCount [

	^ 45

]

{ #category : 'Grail-Fixture' }
ValueFieldsArePrivateTestCase >> fixtureModuleName [

	^ 'value_fields_are_private'

]

{ #category : 'Grail-Fixture' }
ValueFieldsArePrivateTestCase >> fixturePath [

	^ 'tests/python/value_fields_are_private.py'

]

{ #category : 'Grail-Tests' }
ValueFieldsArePrivateTestCase >> testADateOfAnEarlierGrailReads [

	| old new |
	old := self
		___of___: PyDate
		fields: #( #_year #_month #_day )
		values: #( 2020 1 2 ).
	new := PyDate ___fromFields___: 2020 _: 1 _: 2.
	self assert: old @env1:__str__ equals: '2020-01-02'.
	self assert: old = new.
	self assert: old hash equals: new hash.
	self assert: old @env1:toordinal equals: new @env1:toordinal.
	self assert: old @env1:weekday equals: 3.
	self assert: old @env1:___pyHiddenStateNames___ size equals: 6.
	self assert: new @env1:___pyHiddenStateNames___ size equals: 3

]

{ #category : 'Grail-Tests' }
ValueFieldsArePrivateTestCase >> testADatetimeOfAnEarlierGrailReads [

	| old new sum |
	old := self
		___of___: PyDateTime
		fields: #( #_year #_month #_day #_hour #_minute #_second #_microsecond #_fold )
		values: #( 2020 1 2 3 4 5 6 1 ).
	new := PyDateTime ___fromFields___: 2020 _: 1 _: 2 _: 3 _: 4 _: 5 _: 6 _: nil.
	self assert: old @env1:__str__ equals: '2020-01-02 03:04:05.000006'.
	self assert: old = new.
	self assert: old @env1:fold equals: 1.
	self assert: old @env1:tzinfo identical: None.
	sum := old @env1:__add__: (self
		___of___: PyTimedelta
		fields: #( #_days #_seconds #_microseconds )
		values: #( 3 4 5 )).
	self assert: sum @env1:__str__ equals: '2020-01-05 03:04:09.000011'.
	self assert: (sum dynamicInstVarAt: #_year) identical: nil

]

{ #category : 'Grail-Tests' }
ValueFieldsArePrivateTestCase >> testATimeOfAnEarlierGrailReads [

	| old |
	old := self
		___of___: PyTime
		fields: #( #_hour #_minute #_second #_microsecond #_fold )
		values: #( 7 8 9 0 1 ).
	self assert: old @env1:__str__ equals: '07:08:09'.
	self assert: old @env1:fold equals: 1.
	self assert: old @env1:tzinfo identical: None.
	self assert: old = (PyTime ___fromFields___: 7 _: 8 _: 9 _: 0 _: nil)

]
