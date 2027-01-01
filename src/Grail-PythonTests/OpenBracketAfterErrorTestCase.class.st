"
Tests for an open bracket after an error with an ``if'' later in it (issue
#3979), in tests/python/open_bracket_after_error.py
(PythonParser >> ___conditionalReadsToTheEndFrom___:).
"
Class {
	#name : 'OpenBracketAfterErrorTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OpenBracketAfterErrorTestCase >> fixtureCheckCount [

	^ 407

]

{ #category : 'Grail-Fixture' }
OpenBracketAfterErrorTestCase >> fixtureModuleName [

	^ 'open_bracket_after_error'

]

{ #category : 'Grail-Fixture' }
OpenBracketAfterErrorTestCase >> fixturePath [

	^ 'tests/python/open_bracket_after_error.py'

]

{ #category : 'Grail-Fixture' }
OpenBracketAfterErrorTestCase >> fixtureResultsName [

	^ #'r'

]
