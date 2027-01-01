"
An error in an f-string's field is reported before a bracket left open (#4090)
"
Class {
	#name : 'FieldErrorBeforeBracketTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FieldErrorBeforeBracketTestCase >> fixtureCheckCount [

	^ 153

]

{ #category : 'Grail-Fixture' }
FieldErrorBeforeBracketTestCase >> fixtureModuleName [

	^ 'field_error_before_bracket'

]

{ #category : 'Grail-Fixture' }
FieldErrorBeforeBracketTestCase >> fixturePath [

	^ 'tests/python/field_error_before_bracket.py'

]

{ #category : 'Grail-Fixture' }
FieldErrorBeforeBracketTestCase >> fixtureResultsName [

	^ #'r'

]
