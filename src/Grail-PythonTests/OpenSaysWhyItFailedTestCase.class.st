"open() names the reason a file that exists cannot be opened (#3749)."
Class {
	#name : 'OpenSaysWhyItFailedTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OpenSaysWhyItFailedTestCase >> fixtureCheckCount [

	^ 27

]

{ #category : 'Grail-Fixture' }
OpenSaysWhyItFailedTestCase >> fixtureModuleName [

	^ 'open_says_why_it_failed'

]

{ #category : 'Grail-Fixture' }
OpenSaysWhyItFailedTestCase >> fixturePath [

	^ 'tests/python/open_says_why_it_failed.py'

]

{ #category : 'Grail-Fixture' }
OpenSaysWhyItFailedTestCase >> fixtureResultsName [

	^ #'r'

]
