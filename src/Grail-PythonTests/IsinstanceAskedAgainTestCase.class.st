"isinstance() answers the same each time it is asked, between built-in types and for classes that change (#3823)."
Class {
	#name : 'IsinstanceAskedAgainTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
IsinstanceAskedAgainTestCase >> fixtureCheckCount [

	^ 70

]

{ #category : 'Grail-Fixture' }
IsinstanceAskedAgainTestCase >> fixtureModuleName [

	^ 'isinstance_asked_again'

]

{ #category : 'Grail-Fixture' }
IsinstanceAskedAgainTestCase >> fixturePath [

	^ 'tests/python/isinstance_asked_again.py'

]

{ #category : 'Grail-Fixture' }
IsinstanceAskedAgainTestCase >> fixtureResultsName [

	^ #'r'

]
