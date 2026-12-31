"o.m(x) goes through the __getattribute__ that o's class defines in Python, for a
method of its own, one of a Python base and one of a built-in base (#3290).
Grail compiles the call to a send, which read no attribute.

The test loads tests/python/getattribute_sees_calls.py and compares every check
with CPython's answer."
Class {
	#name : 'GetattributeSeesCallsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
GetattributeSeesCallsTestCase >> fixtureCheckCount [

	^ 34

]

{ #category : 'Grail-Fixture' }
GetattributeSeesCallsTestCase >> fixtureModuleName [

	^ 'getattribute_sees_calls'

]

{ #category : 'Grail-Fixture' }
GetattributeSeesCallsTestCase >> fixturePath [

	^ 'tests/python/getattribute_sees_calls.py'

]
