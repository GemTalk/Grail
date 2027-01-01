"
Tests for an error inside the value after a misplaced = (issue #4011), in
tests/python/error_in_equals_value.py
(PythonParser >> ___rhsAfterEqualsIsBitwiseOr___).
"
Class {
	#name : 'ErrorInEqualsValueTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ErrorInEqualsValueTestCase >> fixtureCheckCount [

	^ 488

]

{ #category : 'Grail-Fixture' }
ErrorInEqualsValueTestCase >> fixtureModuleName [

	^ 'error_in_equals_value'

]

{ #category : 'Grail-Fixture' }
ErrorInEqualsValueTestCase >> fixturePath [

	^ 'tests/python/error_in_equals_value.py'

]

{ #category : 'Grail-Fixture' }
ErrorInEqualsValueTestCase >> fixtureResultsName [

	^ #'r'

]
