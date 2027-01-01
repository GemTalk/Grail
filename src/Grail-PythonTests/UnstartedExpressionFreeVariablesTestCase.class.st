"
A generator expression's frame lists its free variables (issues #3155 and #4124).
"
Class {
	#name : 'UnstartedExpressionFreeVariablesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnstartedExpressionFreeVariablesTestCase >> fixtureCheckCount [

	^ 43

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
