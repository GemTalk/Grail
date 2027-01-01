"
Tests for a bare lambda in an f-string or t-string field (issue #3484), in
tests/python/fstring_lambda.py (PythonParser >> #parseLambda and
#___checkStrayLambda___:in:token:field:at:).
"
Class {
	#name : 'FStringLambdaTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FStringLambdaTestCase >> fixtureCheckCount [

	^ 400

]

{ #category : 'Grail-Fixture' }
FStringLambdaTestCase >> fixtureModuleName [

	^ 'fstring_lambda'

]

{ #category : 'Grail-Fixture' }
FStringLambdaTestCase >> fixturePath [

	^ 'tests/python/fstring_lambda.py'

]

{ #category : 'Grail-Fixture' }
FStringLambdaTestCase >> fixtureResultsName [

	^ #'r'

]
