"bytes.decode(encoding, errors) agrees with decode(encoding), at about its speed (#3750)."
Class {
	#name : 'DecodeWithErrorsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DecodeWithErrorsTestCase >> fixtureCheckCount [

	^ 35

]

{ #category : 'Grail-Fixture' }
DecodeWithErrorsTestCase >> fixtureModuleName [

	^ 'decode_with_errors'

]

{ #category : 'Grail-Fixture' }
DecodeWithErrorsTestCase >> fixturePath [

	^ 'tests/python/decode_with_errors.py'

]

{ #category : 'Grail-Fixture' }
DecodeWithErrorsTestCase >> fixtureResultsName [

	^ #'r'

]
