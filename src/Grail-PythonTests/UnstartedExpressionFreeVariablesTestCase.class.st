"
A generator expression's frame lists its free variables before it starts
(issue #3155).
"
Class {
	#name : 'UnstartedExpressionFreeVariablesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnstartedExpressionFreeVariablesTestCase >> fixtureCheckCount [

	^ 28

]

{ #category : 'Grail-Fixture' }
UnstartedExpressionFreeVariablesTestCase >> fixtureModuleName [

	^ 'unstarted_expression_free_variables'

]

{ #category : 'Grail-Fixture' }
UnstartedExpressionFreeVariablesTestCase >> fixturePath [

	^ 'tests/python/unstarted_expression_free_variables.py'

]

{ #category : 'Grail-Fixture' }
UnstartedExpressionFreeVariablesTestCase >> fixtureResultsName [

	^ #'r'

]
