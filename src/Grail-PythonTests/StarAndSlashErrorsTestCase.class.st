"
Tests for the errors at a star or a slash (issues #3346 and #4002), in
tests/python/star_and_slash_errors.py (PythonParser >>
parseFunctionParametersUntil: and ___signalStarredDictValue___:).
"
Class {
	#name : 'StarAndSlashErrorsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StarAndSlashErrorsTestCase >> fixtureCheckCount [

	^ 448

]

{ #category : 'Grail-Fixture' }
StarAndSlashErrorsTestCase >> fixtureModuleName [

	^ 'star_and_slash_errors'

]

{ #category : 'Grail-Fixture' }
StarAndSlashErrorsTestCase >> fixturePath [

	^ 'tests/python/star_and_slash_errors.py'

]

{ #category : 'Grail-Fixture' }
StarAndSlashErrorsTestCase >> fixtureResultsName [

	^ #'r'

]
