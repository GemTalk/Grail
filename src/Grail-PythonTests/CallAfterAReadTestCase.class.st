"Reading a module's function as a value (``g = f'') left its handle in the
module's slot, where a call of f looks for a rebound name, so every later call
took the general path: 8 times the time and 6 times the stack (#3933).  The
call site now asks the slot's value whether it is the def's own handle (Object
>> ___isHandleOf___:in:).

The fixture, tests/python/call_after_a_read.py, checks that and every other
thing the slot can hold, against CPython's answers."
Class {
	#name : 'CallAfterAReadTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CallAfterAReadTestCase >> fixtureCheckCount [

	^ 22

]

{ #category : 'Grail-Fixture' }
CallAfterAReadTestCase >> fixtureModuleName [

	^ 'call_after_a_read'

]

{ #category : 'Grail-Fixture' }
CallAfterAReadTestCase >> fixturePath [

	^ 'tests/python/call_after_a_read.py'

]

{ #category : 'Grail-Fixture' }
CallAfterAReadTestCase >> fixtureResultsName [

	^ #'r'

]
