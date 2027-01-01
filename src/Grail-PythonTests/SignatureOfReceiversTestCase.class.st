"
inspect.signature() of a method with a positional-only receiver and of EnumType
(issues #2640 and #2631).
"
Class {
	#name : 'SignatureOfReceiversTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SignatureOfReceiversTestCase >> fixtureCheckCount [

	^ 50

]

{ #category : 'Grail-Fixture' }
SignatureOfReceiversTestCase >> fixtureModuleName [

	^ 'signature_of_receivers'

]

{ #category : 'Grail-Fixture' }
SignatureOfReceiversTestCase >> fixturePath [

	^ 'tests/python/signature_of_receivers.py'

]

{ #category : 'Grail-Fixture' }
SignatureOfReceiversTestCase >> fixtureResultsName [

	^ #'r'

]
