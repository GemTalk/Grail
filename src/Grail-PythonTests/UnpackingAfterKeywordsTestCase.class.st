"
Tests for a ``*'' after a ``**'' in a call (issue #3497), in
tests/python/unpacking_after_keywords.py (PythonParser >>
___signalUnpackingAfterKeywordsFrom___:in:star:).
"
Class {
	#name : 'UnpackingAfterKeywordsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnpackingAfterKeywordsTestCase >> fixtureCheckCount [

	^ 451

]

{ #category : 'Grail-Fixture' }
UnpackingAfterKeywordsTestCase >> fixtureModuleName [

	^ 'unpacking_after_keywords'

]

{ #category : 'Grail-Fixture' }
UnpackingAfterKeywordsTestCase >> fixturePath [

	^ 'tests/python/unpacking_after_keywords.py'

]

{ #category : 'Grail-Fixture' }
UnpackingAfterKeywordsTestCase >> fixtureResultsName [

	^ #'r'

]
