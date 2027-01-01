"
Tests for the error after a starred expression in an f-string or t-string
field (issue #4001), in tests/python/starred_field_stray.py (PythonParser >>
___signalFieldStrayIn___:token:field:at:).
"
Class {
	#name : 'StarredFieldStrayTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StarredFieldStrayTestCase >> fixtureCheckCount [

	^ 220

]

{ #category : 'Grail-Fixture' }
StarredFieldStrayTestCase >> fixtureModuleName [

	^ 'starred_field_stray'

]

{ #category : 'Grail-Fixture' }
StarredFieldStrayTestCase >> fixturePath [

	^ 'tests/python/starred_field_stray.py'

]

{ #category : 'Grail-Fixture' }
StarredFieldStrayTestCase >> fixtureResultsName [

	^ #'r'

]
