"
Places inside an f-string field, after a comment in it and in its own
brackets, are CPython's (issues #4071 and #4072).
"
Class {
	#name : 'FstringFieldPlacesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FstringFieldPlacesTestCase >> fixtureCheckCount [

	^ 150

]

{ #category : 'Grail-Fixture' }
FstringFieldPlacesTestCase >> fixtureModuleName [

	^ 'fstring_field_places'

]

{ #category : 'Grail-Fixture' }
FstringFieldPlacesTestCase >> fixturePath [

	^ 'tests/python/fstring_field_places.py'

]

{ #category : 'Grail-Fixture' }
FstringFieldPlacesTestCase >> fixtureResultsName [

	^ #'r'

]
