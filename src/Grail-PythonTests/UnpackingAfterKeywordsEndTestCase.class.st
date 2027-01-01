"
Tests for where the error for a * after a ** ends (issue #3949), in
tests/python/unpacking_after_keywords_end.py
(PythonParser >> ___signalUnpackingAfterKeywordsFrom___:in:readTo:).
"
Class {
	#name : 'UnpackingAfterKeywordsEndTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnpackingAfterKeywordsEndTestCase >> fixtureCheckCount [

	^ 394

]

{ #category : 'Grail-Fixture' }
UnpackingAfterKeywordsEndTestCase >> fixtureModuleName [

	^ 'unpacking_after_keywords_end'

]

{ #category : 'Grail-Fixture' }
UnpackingAfterKeywordsEndTestCase >> fixturePath [

	^ 'tests/python/unpacking_after_keywords_end.py'

]

{ #category : 'Grail-Fixture' }
UnpackingAfterKeywordsEndTestCase >> fixtureResultsName [

	^ #'r'

]
