"from m import f reads what the module holds, when m is written in Smalltalk.

The test loads tests/python/from_import_of_a_replaced_function.py and compares every check with CPython's
answer."
Class {
	#name : 'FromImportOfAReplacedFunctionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FromImportOfAReplacedFunctionTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
FromImportOfAReplacedFunctionTestCase >> fixtureModuleName [

	^ 'from_import_of_a_replaced_function'

]

{ #category : 'Grail-Fixture' }
FromImportOfAReplacedFunctionTestCase >> fixturePath [

	^ 'tests/python/from_import_of_a_replaced_function.py'

]

{ #category : 'Grail-Fixture' }
FromImportOfAReplacedFunctionTestCase >> fixtureResultsName [

	^ #'r'

]
