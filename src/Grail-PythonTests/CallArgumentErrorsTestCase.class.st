"
A call whose arguments do not fit the def, the receiver passed by keyword included (#1370, #2608, #2650), the parameter a misspelled keyword is nearest to (#3149), and the errors of x in s (#2785, #2786).
"
Class {
	#name : 'CallArgumentErrorsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CallArgumentErrorsTestCase >> fixtureCheckCount [

	^ 222

]

{ #category : 'Grail-Fixture' }
CallArgumentErrorsTestCase >> fixtureModuleName [

	^ 'call_argument_errors'

]

{ #category : 'Grail-Fixture' }
CallArgumentErrorsTestCase >> fixturePath [

	^ 'tests/python/call_argument_errors.py'

]

{ #category : 'Grail-Fixture' }
CallArgumentErrorsTestCase >> fixtureResultsName [

	^ #'r'

]
