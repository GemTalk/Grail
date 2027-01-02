"
A function's __module__ and __globals__ come from where it was written, not from its class (#3883).
"
Class {
	#name : 'FunctionModuleNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FunctionModuleNamesTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
FunctionModuleNamesTestCase >> fixtureModuleName [

	^ 'function_module_names'

]

{ #category : 'Grail-Fixture' }
FunctionModuleNamesTestCase >> fixturePath [

	^ 'tests/python/function_module_names.py'

]

{ #category : 'Grail-Fixture' }
FunctionModuleNamesTestCase >> fixtureResultsName [

	^ #'r'

]
