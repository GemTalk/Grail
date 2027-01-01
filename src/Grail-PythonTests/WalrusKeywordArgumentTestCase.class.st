"
Tests for ``f(b := 1 = 2)'' (issue #3504), in
tests/python/walrus_keyword_argument.py (PythonParser >> parseCallArgList).
"
Class {
	#name : 'WalrusKeywordArgumentTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
WalrusKeywordArgumentTestCase >> fixtureCheckCount [

	^ 250

]

{ #category : 'Grail-Fixture' }
WalrusKeywordArgumentTestCase >> fixtureModuleName [

	^ 'walrus_keyword_argument'

]

{ #category : 'Grail-Fixture' }
WalrusKeywordArgumentTestCase >> fixturePath [

	^ 'tests/python/walrus_keyword_argument.py'

]

{ #category : 'Grail-Fixture' }
WalrusKeywordArgumentTestCase >> fixtureResultsName [

	^ #'r'

]
