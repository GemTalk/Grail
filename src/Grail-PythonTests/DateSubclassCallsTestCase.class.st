"A date, datetime or time made from a subclass's instance, or by one of its
alternate constructors, is made by calling the subclass (#3912).

The test loads tests/python/date_subclass_calls.py and compares every check with
CPython's answer."
Class {
	#name : 'DateSubclassCallsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DateSubclassCallsTestCase >> fixtureCheckCount [

	^ 28

]

{ #category : 'Grail-Fixture' }
DateSubclassCallsTestCase >> fixtureModuleName [

	^ 'date_subclass_calls'

]

{ #category : 'Grail-Fixture' }
DateSubclassCallsTestCase >> fixturePath [

	^ 'tests/python/date_subclass_calls.py'

]

{ #category : 'Grail-Fixture' }
DateSubclassCallsTestCase >> fixtureResultsName [

	^ 'r'

]
