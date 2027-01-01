"
Tests for the extent of ``invalid syntax'' at an f-string (issue #3473), in
tests/python/error_at_fstring.py (PythonParser >>
___raise___:message:at:).
"
Class {
	#name : 'ErrorAtFStringTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ErrorAtFStringTestCase >> fixtureCheckCount [

	^ 320

]

{ #category : 'Grail-Fixture' }
ErrorAtFStringTestCase >> fixtureModuleName [

	^ 'error_at_fstring'

]

{ #category : 'Grail-Fixture' }
ErrorAtFStringTestCase >> fixturePath [

	^ 'tests/python/error_at_fstring.py'

]

{ #category : 'Grail-Fixture' }
ErrorAtFStringTestCase >> fixtureResultsName [

	^ #'r'

]
