"A method read off a class is the one function its definer holds (#3817):
through a second base, for an inherited @staticmethod, and after a store on an
instance.

The test loads tests/python/one_function_per_method.py and compares every check
with CPython's answer."
Class {
	#name : 'OneFunctionPerMethodTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
OneFunctionPerMethodTestCase >> fixtureCheckCount [

	^ 43

]

{ #category : 'Grail-Fixture' }
OneFunctionPerMethodTestCase >> fixtureModuleName [

	^ 'one_function_per_method'

]

{ #category : 'Grail-Fixture' }
OneFunctionPerMethodTestCase >> fixturePath [

	^ 'tests/python/one_function_per_method.py'

]

{ #category : 'Grail-Fixture' }
OneFunctionPerMethodTestCase >> fixtureResultsName [

	^ #'r'

]
