"An argument error names a function by the __qualname__ it has when it is called
(#3762).

The test loads tests/python/argument_errors_live_name.py and compares every
check with CPython's answer."
Class {
	#name : 'ArgumentErrorsLiveNameTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ArgumentErrorsLiveNameTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
ArgumentErrorsLiveNameTestCase >> fixtureModuleName [

	^ 'argument_errors_live_name'

]

{ #category : 'Grail-Fixture' }
ArgumentErrorsLiveNameTestCase >> fixturePath [

	^ 'tests/python/argument_errors_live_name.py'

]
