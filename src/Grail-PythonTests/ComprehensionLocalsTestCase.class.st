"
locals(), vars() and dir() in a comprehension at module level list the comprehension's variables (#2396).
"
Class {
	#name : 'ComprehensionLocalsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ComprehensionLocalsTestCase >> fixtureCheckCount [

	^ 20

]

{ #category : 'Grail-Fixture' }
ComprehensionLocalsTestCase >> fixtureModuleName [

	^ 'comprehension_locals'

]

{ #category : 'Grail-Fixture' }
ComprehensionLocalsTestCase >> fixturePath [

	^ 'tests/python/comprehension_locals.py'

]

{ #category : 'Grail-Fixture' }
ComprehensionLocalsTestCase >> fixtureResultsName [

	^ #'r'

]
